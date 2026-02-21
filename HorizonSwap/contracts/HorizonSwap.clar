;; HorizonSwap - Decentralized Exchange Protocol
;; Constant-product AMM on Stacks with Bitcoin finality

;; Constants
(define-constant contract-authority tx-sender)
(define-constant err-unauthorized (err u300))
(define-constant err-paused (err u301))
(define-constant err-insufficient-liquidity (err u302))
(define-constant err-invalid-value (err u303))
(define-constant err-slippage-exceeded (err u304))
(define-constant err-zero-amount (err u305))
(define-constant err-bridge-exists (err u306))
(define-constant err-bridge-not-found (err u307))
(define-constant err-insufficient-balance (err u308))

(define-constant multiplier u1000)
(define-constant protocol-fee u3) ;; 0.3% fee per swap

;; State Variables
(define-data-var bridge-sequence uint u0)

;; Storage Maps
(define-map horizon-bridges
  { bridge-id: uint }
  {
    asset-north: principal,
    asset-south: principal,
    stock-north: uint,
    stock-south: uint,
    horizon-supply: uint
  }
)

(define-map horizon-positions
  { bridge-id: uint, trader: principal }
  { horizon-amount: uint }
)

(define-map bridge-registry
  { owner: principal, asset-north: principal, asset-south: principal }
  { bridge-id: uint }
)

;; Read-only Functions

(define-read-only (get-bridge (bridge-id uint))
  (map-get? horizon-bridges { bridge-id: bridge-id })
)

(define-read-only (get-horizon-position (bridge-id uint) (trader principal))
  (default-to
    { horizon-amount: u0 }
    (map-get? horizon-positions { bridge-id: bridge-id, trader: trader })
  )
)

(define-read-only (locate-bridge (asset-north principal) (asset-south principal))
  (map-get? bridge-registry { owner: contract-authority, asset-north: asset-north, asset-south: asset-south })
)

(define-read-only (compute-result (amount-in uint) (stock-in uint) (stock-out uint))
  (let
    (
      (amount-in-with-fee (- (* amount-in (- multiplier protocol-fee)) u0))
      (numerator (* amount-in-with-fee stock-out))
      (denominator (+ (* stock-in multiplier) amount-in-with-fee))
    )
    (ok (/ numerator denominator))
  )
)

(define-read-only (project-swap (bridge-id uint) (asset-in principal) (amount-in uint))
  (let
    (
      (bridge (unwrap! (get-bridge bridge-id) err-bridge-not-found))
      (asset-north (get asset-north bridge))
      (asset-south (get asset-south bridge))
      (stock-north (get stock-north bridge))
      (stock-south (get stock-south bridge))
    )
    (if (is-eq asset-in asset-north)
      (compute-result amount-in stock-north stock-south)
      (if (is-eq asset-in asset-south)
        (compute-result amount-in stock-south stock-north)
        err-bridge-not-found
      )
    )
  )
)

;; Helper Functions

(define-private (min-of (x uint) (y uint))
  (if (< x y) x y)
)

;; Public Functions

(define-public (construct-bridge (asset-north principal) (asset-south principal) (seed-north uint) (seed-south uint))
  (let
    (
      (bridge-id (var-get bridge-sequence))
      (initial-horizon (sqrti (* seed-north seed-south)))
    )
    (asserts! (> seed-north u0) err-zero-amount)
    (asserts! (> seed-south u0) err-zero-amount)
    (asserts! (is-none (locate-bridge asset-north asset-south)) err-bridge-exists)

    ;; Store bridge state
    (map-set horizon-bridges
      { bridge-id: bridge-id }
      {
        asset-north: asset-north,
        asset-south: asset-south,
        stock-north: seed-north,
        stock-south: seed-south,
        horizon-supply: initial-horizon
      }
    )

    ;; Register bridge
    (map-set bridge-registry
      { owner: contract-authority, asset-north: asset-north, asset-south: asset-south }
      { bridge-id: bridge-id }
    )

    ;; Credit initial horizon tokens
    (map-set horizon-positions
      { bridge-id: bridge-id, trader: tx-sender }
      { horizon-amount: initial-horizon }
    )

    ;; Advance sequence
    (var-set bridge-sequence (+ bridge-id u1))

    (ok bridge-id)
  )
)

(define-public (supply-bridge (bridge-id uint) (amount-north uint) (amount-south uint) (min-horizon uint))
  (let
    (
      (bridge (unwrap! (get-bridge bridge-id) err-bridge-not-found))
      (stock-north (get stock-north bridge))
      (stock-south (get stock-south bridge))
      (horizon-supply (get horizon-supply bridge))
      (horizon-minted (min-of
        (/ (* amount-north horizon-supply) stock-north)
        (/ (* amount-south horizon-supply) stock-south)
      ))
      (current-horizon (get horizon-amount (get-horizon-position bridge-id tx-sender)))
    )
    (asserts! (> amount-north u0) err-zero-amount)
    (asserts! (> amount-south u0) err-zero-amount)
    (asserts! (>= horizon-minted min-horizon) err-slippage-exceeded)

    ;; Update stock
    (map-set horizon-bridges
      { bridge-id: bridge-id }
      (merge bridge {
        stock-north: (+ stock-north amount-north),
        stock-south: (+ stock-south amount-south),
        horizon-supply: (+ horizon-supply horizon-minted)
      })
    )

    ;; Update horizon position
    (map-set horizon-positions
      { bridge-id: bridge-id, trader: tx-sender }
      { horizon-amount: (+ current-horizon horizon-minted) }
    )

    (ok horizon-minted)
  )
)

(define-public (extract-bridge (bridge-id uint) (horizon-burned uint) (min-north uint) (min-south uint))
  (let
    (
      (bridge (unwrap! (get-bridge bridge-id) err-bridge-not-found))
      (stock-north (get stock-north bridge))
      (stock-south (get stock-south bridge))
      (horizon-supply (get horizon-supply bridge))
      (current-horizon (get horizon-amount (get-horizon-position bridge-id tx-sender)))
      (out-north (/ (* horizon-burned stock-north) horizon-supply))
      (out-south (/ (* horizon-burned stock-south) horizon-supply))
    )
    (asserts! (> horizon-burned u0) err-zero-amount)
    (asserts! (>= current-horizon horizon-burned) err-insufficient-balance)
    (asserts! (>= out-north min-north) err-slippage-exceeded)
    (asserts! (>= out-south min-south) err-slippage-exceeded)

    ;; Update stock
    (map-set horizon-bridges
      { bridge-id: bridge-id }
      (merge bridge {
        stock-north: (- stock-north out-north),
        stock-south: (- stock-south out-south),
        horizon-supply: (- horizon-supply horizon-burned)
      })
    )

    ;; Update horizon position
    (map-set horizon-positions
      { bridge-id: bridge-id, trader: tx-sender }
      { horizon-amount: (- current-horizon horizon-burned) }
    )

    (ok { out-north: out-north, out-south: out-south })
  )
)

(define-public (convert-north-to-south (bridge-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (bridge (unwrap! (get-bridge bridge-id) err-bridge-not-found))
      (stock-north (get stock-north bridge))
      (stock-south (get stock-south bridge))
      (amount-out (unwrap! (compute-result amount-in stock-north stock-south) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update stock
    (map-set horizon-bridges
      { bridge-id: bridge-id }
      (merge bridge {
        stock-north: (+ stock-north amount-in),
        stock-south: (- stock-south amount-out)
      })
    )

    (ok amount-out)
  )
)

(define-public (convert-south-to-north (bridge-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (bridge (unwrap! (get-bridge bridge-id) err-bridge-not-found))
      (stock-north (get stock-north bridge))
      (stock-south (get stock-south bridge))
      (amount-out (unwrap! (compute-result amount-in stock-south stock-north) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update stock
    (map-set horizon-bridges
      { bridge-id: bridge-id }
      (merge bridge {
        stock-north: (- stock-north amount-out),
        stock-south: (+ stock-south amount-in)
      })
    )

    (ok amount-out)
  )
)