;; Fluxus - Automated Market Maker on Stacks
;; A constant product AMM (x * y = k) for decentralized token swapping

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-insufficient-liquidity (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-slippage-exceeded (err u104))
(define-constant err-zero-amount (err u105))
(define-constant err-pool-exists (err u106))
(define-constant err-pool-not-found (err u107))
(define-constant err-insufficient-balance (err u108))

(define-constant fee-denominator u1000)
(define-constant fee-numerator u3) ;; 0.3% fee

;; Data Variables
(define-data-var pool-nonce uint u0)

;; Data Maps
(define-map pools
  { pool-id: uint }
  {
    token-x: principal,
    token-y: principal,
    reserve-x: uint,
    reserve-y: uint,
    total-supply: uint
  }
)

(define-map liquidity-balances
  { pool-id: uint, provider: principal }
  { balance: uint }
)

(define-map user-pools
  { owner: principal, token-x: principal, token-y: principal }
  { pool-id: uint }
)

;; Read-only functions

(define-read-only (get-pool (pool-id uint))
  (map-get? pools { pool-id: pool-id })
)

(define-read-only (get-liquidity-balance (pool-id uint) (provider principal))
  (default-to 
    { balance: u0 }
    (map-get? liquidity-balances { pool-id: pool-id, provider: provider })
  )
)

(define-read-only (get-pool-id (token-x principal) (token-y principal))
  (map-get? user-pools { owner: contract-owner, token-x: token-x, token-y: token-y })
)

(define-read-only (calculate-output (amount-in uint) (reserve-in uint) (reserve-out uint))
  (let
    (
      (amount-in-with-fee (- (* amount-in (- fee-denominator fee-numerator)) u0))
      (numerator (* amount-in-with-fee reserve-out))
      (denominator (+ (* reserve-in fee-denominator) amount-in-with-fee))
    )
    (ok (/ numerator denominator))
  )
)

(define-read-only (quote-swap (pool-id uint) (token-in principal) (amount-in uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (token-x (get token-x pool))
      (token-y (get token-y pool))
      (reserve-x (get reserve-x pool))
      (reserve-y (get reserve-y pool))
    )
    (if (is-eq token-in token-x)
      (calculate-output amount-in reserve-x reserve-y)
      (if (is-eq token-in token-y)
        (calculate-output amount-in reserve-y reserve-x)
        err-pool-not-found
      )
    )
  )
)

;; Private functions

(define-private (min-of (a uint) (b uint))
  (if (< a b) a b)
)

;; Public functions

(define-public (create-pool (token-x principal) (token-y principal) (amount-x uint) (amount-y uint))
  (let
    (
      (new-pool-id (var-get pool-nonce))
      (initial-liquidity (sqrti (* amount-x amount-y)))
    )
    (asserts! (> amount-x u0) err-zero-amount)
    (asserts! (> amount-y u0) err-zero-amount)
    (asserts! (is-none (get-pool-id token-x token-y)) err-pool-exists)
    
    ;; Create pool
    (map-set pools
      { pool-id: new-pool-id }
      {
        token-x: token-x,
        token-y: token-y,
        reserve-x: amount-x,
        reserve-y: amount-y,
        total-supply: initial-liquidity
      }
    )
    
    ;; Set pool mapping
    (map-set user-pools
      { owner: contract-owner, token-x: token-x, token-y: token-y }
      { pool-id: new-pool-id }
    )
    
    ;; Mint initial liquidity tokens
    (map-set liquidity-balances
      { pool-id: new-pool-id, provider: tx-sender }
      { balance: initial-liquidity }
    )
    
    ;; Increment nonce
    (var-set pool-nonce (+ new-pool-id u1))
    
    (ok new-pool-id)
  )
)

(define-public (add-liquidity (pool-id uint) (amount-x uint) (amount-y uint) (min-liquidity uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (reserve-x (get reserve-x pool))
      (reserve-y (get reserve-y pool))
      (total-supply (get total-supply pool))
      (liquidity-minted (min-of 
        (/ (* amount-x total-supply) reserve-x)
        (/ (* amount-y total-supply) reserve-y)
      ))
      (current-balance (get balance (get-liquidity-balance pool-id tx-sender)))
    )
    (asserts! (> amount-x u0) err-zero-amount)
    (asserts! (> amount-y u0) err-zero-amount)
    (asserts! (>= liquidity-minted min-liquidity) err-slippage-exceeded)
    
    ;; Update pool reserves
    (map-set pools
      { pool-id: pool-id }
      (merge pool {
        reserve-x: (+ reserve-x amount-x),
        reserve-y: (+ reserve-y amount-y),
        total-supply: (+ total-supply liquidity-minted)
      })
    )
    
    ;; Update liquidity balance
    (map-set liquidity-balances
      { pool-id: pool-id, provider: tx-sender }
      { balance: (+ current-balance liquidity-minted) }
    )
    
    (ok liquidity-minted)
  )
)

(define-public (remove-liquidity (pool-id uint) (liquidity-amount uint) (min-x uint) (min-y uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (reserve-x (get reserve-x pool))
      (reserve-y (get reserve-y pool))
      (total-supply (get total-supply pool))
      (current-balance (get balance (get-liquidity-balance pool-id tx-sender)))
      (amount-x (/ (* liquidity-amount reserve-x) total-supply))
      (amount-y (/ (* liquidity-amount reserve-y) total-supply))
    )
    (asserts! (> liquidity-amount u0) err-zero-amount)
    (asserts! (>= current-balance liquidity-amount) err-insufficient-balance)
    (asserts! (>= amount-x min-x) err-slippage-exceeded)
    (asserts! (>= amount-y min-y) err-slippage-exceeded)
    
    ;; Update pool reserves
    (map-set pools
      { pool-id: pool-id }
      (merge pool {
        reserve-x: (- reserve-x amount-x),
        reserve-y: (- reserve-y amount-y),
        total-supply: (- total-supply liquidity-amount)
      })
    )
    
    ;; Update liquidity balance
    (map-set liquidity-balances
      { pool-id: pool-id, provider: tx-sender }
      { balance: (- current-balance liquidity-amount) }
    )
    
    (ok { amount-x: amount-x, amount-y: amount-y })
  )
)

(define-public (swap-exact-x-for-y (pool-id uint) (amount-in uint) (min-amount-out uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (reserve-x (get reserve-x pool))
      (reserve-y (get reserve-y pool))
      (amount-out (unwrap! (calculate-output amount-in reserve-x reserve-y) err-invalid-amount))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-amount-out) err-slippage-exceeded)
    
    ;; Update pool reserves
    (map-set pools
      { pool-id: pool-id }
      (merge pool {
        reserve-x: (+ reserve-x amount-in),
        reserve-y: (- reserve-y amount-out)
      })
    )
    
    (ok amount-out)
  )
)

(define-public (swap-exact-y-for-x (pool-id uint) (amount-in uint) (min-amount-out uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (reserve-x (get reserve-x pool))
      (reserve-y (get reserve-y pool))
      (amount-out (unwrap! (calculate-output amount-in reserve-y reserve-x) err-invalid-amount))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-amount-out) err-slippage-exceeded)
    
    ;; Update pool reserves
    (map-set pools
      { pool-id: pool-id }
      (merge pool {
        reserve-x: (- reserve-x amount-out),
        reserve-y: (+ reserve-y amount-in)
      })
    )
    
    (ok amount-out)
  )
)
