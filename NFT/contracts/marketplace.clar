;; NFT Marketplace with Escrow
;; A decentralized marketplace for trading NFTs with built-in escrow protection

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-listed (err u102))
(define-constant err-not-listed (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-invalid-price (err u106))
(define-constant err-self-transfer (err u107))
(define-constant err-paused (err u108))

;; Data Variables
(define-data-var platform-fee-percentage uint u250) ;; 2.5% (basis points)
(define-data-var contract-paused bool false)
(define-data-var total-sales uint u0)
(define-data-var total-volume uint u0)

;; Data Maps
(define-map listings
  { token-id: uint }
  {
    seller: principal,
    price: uint,
    listed-at: uint
  }
)

(define-map user-sales principal uint)
(define-map user-purchases principal uint)
(define-map offers
  { token-id: uint, buyer: principal }
  { amount: uint, expires-at: uint }
)

(define-map nft-ownership { token-id: uint } principal)
(define-map royalties { token-id: uint } { creator: principal, percentage: uint })

;; Private Functions
(define-private (calculate-fee (price uint))
  (/ (* price (var-get platform-fee-percentage)) u10000)
)

(define-private (transfer-with-fee (amount uint) (seller principal))
  (let (
    (fee (calculate-fee amount))
    (seller-amount (- amount fee))
  )
    (begin
      (try! (stx-transfer? fee tx-sender contract-owner))
      (try! (stx-transfer? seller-amount tx-sender seller))
      (ok true)
    )
  )
)

(define-private (pay-royalty (token-id uint) (sale-price uint) (seller principal))
  (match (map-get? royalties { token-id: token-id })
    royalty-info
    (let (
      (royalty-amount (/ (* sale-price (get percentage royalty-info)) u10000))
      (remaining (- sale-price royalty-amount))
    )
      (if (> royalty-amount u0)
        (begin
          (try! (stx-transfer? royalty-amount tx-sender (get creator royalty-info)))
          (try! (transfer-with-fee remaining seller))
          (ok true)
        )
        (transfer-with-fee sale-price seller)
      )
    )
    (transfer-with-fee sale-price seller)
  )
)

;; Public Functions - NFT Management
(define-public (mint-nft (token-id uint) (royalty-pct uint))
  (begin
    (asserts! (is-none (map-get? nft-ownership { token-id: token-id })) err-already-listed)
    (asserts! (<= royalty-pct u1000) err-invalid-price) ;; Max 10% royalty
    (map-set nft-ownership { token-id: token-id } tx-sender)
    (map-set royalties { token-id: token-id } { creator: tx-sender, percentage: royalty-pct })
    (ok token-id)
  )
)

(define-public (transfer-nft (token-id uint) (recipient principal))
  (let ((owner (unwrap! (map-get? nft-ownership { token-id: token-id }) err-not-found)))
    (asserts! (is-eq tx-sender owner) err-unauthorized)
    (asserts! (not (is-eq tx-sender recipient)) err-self-transfer)
    (asserts! (is-none (map-get? listings { token-id: token-id })) err-already-listed)
    (map-set nft-ownership { token-id: token-id } recipient)
    (ok true)
  )
)

;; Public Functions - Marketplace
(define-public (list-nft (token-id uint) (price uint))
  (let ((owner (unwrap! (map-get? nft-ownership { token-id: token-id }) err-not-found)))
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (is-eq tx-sender owner) err-unauthorized)
    (asserts! (> price u0) err-invalid-price)
    (asserts! (is-none (map-get? listings { token-id: token-id })) err-already-listed)
    (map-set listings { token-id: token-id } {
      seller: tx-sender,
      price: price,
      listed-at: block-height
    })
    (ok true)
  )
)

(define-public (unlist-nft (token-id uint))
  (let ((listing (unwrap! (map-get? listings { token-id: token-id }) err-not-listed)))
    (asserts! (is-eq tx-sender (get seller listing)) err-unauthorized)
    (map-delete listings { token-id: token-id })
    (ok true)
  )
)

(define-public (update-price (token-id uint) (new-price uint))
  (let ((listing (unwrap! (map-get? listings { token-id: token-id }) err-not-listed)))
    (asserts! (is-eq tx-sender (get seller listing)) err-unauthorized)
    (asserts! (> new-price u0) err-invalid-price)
    (map-set listings { token-id: token-id } (merge listing { price: new-price }))
    (ok true)
  )
)

(define-public (buy-nft (token-id uint))
  (let (
    (listing (unwrap! (map-get? listings { token-id: token-id }) err-not-listed))
    (seller (get seller listing))
    (price (get price listing))
  )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (not (is-eq tx-sender seller)) err-self-transfer)
    (try! (pay-royalty token-id price seller))
    (map-set nft-ownership { token-id: token-id } tx-sender)
    (map-delete listings { token-id: token-id })
    (map-set user-sales seller (+ (default-to u0 (map-get? user-sales seller)) u1))
    (map-set user-purchases tx-sender (+ (default-to u0 (map-get? user-purchases tx-sender)) u1))
    (var-set total-sales (+ (var-get total-sales) u1))
    (var-set total-volume (+ (var-get total-volume) price))
    (ok true)
  )
)

;; Offer System
(define-public (make-offer (token-id uint) (amount uint) (duration uint))
  (begin
    (asserts! (> amount u0) err-invalid-price)
    (asserts! (is-some (map-get? nft-ownership { token-id: token-id })) err-not-found)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set offers { token-id: token-id, buyer: tx-sender } {
      amount: amount,
      expires-at: (+ block-height duration)
    })
    (ok true)
  )
)

(define-public (accept-offer (token-id uint) (buyer principal))
  (let (
    (owner (unwrap! (map-get? nft-ownership { token-id: token-id }) err-not-found))
    (offer (unwrap! (map-get? offers { token-id: token-id, buyer: buyer }) err-not-found))
  )
    (asserts! (is-eq tx-sender owner) err-unauthorized)
    (asserts! (<= block-height (get expires-at offer)) err-not-found)
    (try! (as-contract (pay-royalty token-id (get amount offer) owner)))
    (map-set nft-ownership { token-id: token-id } buyer)
    (map-delete offers { token-id: token-id, buyer: buyer })
    (map-delete listings { token-id: token-id })
    (var-set total-sales (+ (var-get total-sales) u1))
    (var-set total-volume (+ (var-get total-volume) (get amount offer)))
    (ok true)
  )
)

(define-public (cancel-offer (token-id uint))
  (let ((offer (unwrap! (map-get? offers { token-id: token-id, buyer: tx-sender }) err-not-found)))
    (try! (as-contract (stx-transfer? (get amount offer) tx-sender tx-sender)))
    (map-delete offers { token-id: token-id, buyer: tx-sender })
    (ok true)
  )
)

;; Admin Functions
(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-price) ;; Max 10%
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; Read-Only Functions
(define-read-only (get-listing (token-id uint))
  (map-get? listings { token-id: token-id })
)

(define-read-only (get-owner (token-id uint))
  (map-get? nft-ownership { token-id: token-id })
)

(define-read-only (get-offer (token-id uint) (buyer principal))
  (map-get? offers { token-id: token-id, buyer: buyer })
)

(define-read-only (get-platform-fee)
  (var-get platform-fee-percentage)
)

(define-read-only (get-user-stats (user principal))
  (ok {
    sales: (default-to u0 (map-get? user-sales user)),
    purchases: (default-to u0 (map-get? user-purchases user))
  })
)

(define-read-only (get-marketplace-stats)
  (ok {
    total-sales: (var-get total-sales),
    total-volume: (var-get total-volume),
    platform-fee: (var-get platform-fee-percentage),
    paused: (var-get contract-paused)
  })
)

(define-read-only (get-royalty-info (token-id uint))
  (map-get? royalties { token-id: token-id })
)

(define-read-only (is-paused)
  (var-get contract-paused)
)