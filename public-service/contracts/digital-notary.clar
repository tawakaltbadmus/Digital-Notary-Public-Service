;; Digital Notary Public Service Smart Contract
;; A decentralized notarization system for document verification

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-notary (err u104))
(define-constant err-expired (err u105))
(define-constant err-revoked (err u106))
(define-constant err-invalid-fee (err u107))
(define-constant err-invalid-input (err u108))
(define-constant err-invalid-expiry (err u109))

;; Data Variables
(define-data-var notarization-fee uint u1000000) ;; 1 STX in microSTX
(define-data-var total-notarizations uint u0)
(define-data-var contract-active bool true)
(define-data-var max-expiry-blocks uint u52560) ;; ~1 year in blocks

;; Data Maps
(define-map notarized-documents
  { doc-hash: (buff 32) }
  {
    notary: principal,
    owner: principal,
    timestamp: uint,
    expiry: uint,
    metadata: (string-ascii 256),
    revoked: bool,
    witnesses: (list 5 principal)
  }
)

(define-map authorized-notaries
  { notary: principal }
  {
    active: bool,
    total-notarizations: uint,
    registration-time: uint,
    license-number: (string-ascii 64)
  }
)

(define-map user-documents
  { owner: principal, doc-id: uint }
  { doc-hash: (buff 32) }
)

(define-map user-doc-count
  { owner: principal }
  { count: uint }
)

(define-map notary-reputation
  { notary: principal }
  { score: uint, total-votes: uint }
)

;; Private Functions
(define-private (is-contract-active)
  (var-get contract-active)
)

(define-private (is-authorized-notary (notary principal))
  (match (map-get? authorized-notaries { notary: notary })
    entry (get active entry)
    false
  )
)

(define-private (increment-notarization-count (notary principal))
  (match (map-get? authorized-notaries { notary: notary })
    entry (map-set authorized-notaries
      { notary: notary }
      (merge entry { total-notarizations: (+ (get total-notarizations entry) u1) })
    )
    false
  )
)

(define-private (is-valid-license (license (string-ascii 64)))
  (> (len license) u0)
)

(define-private (is-valid-expiry (expiry-blocks uint))
  (and (> expiry-blocks u0) (<= expiry-blocks (var-get max-expiry-blocks)))
)

(define-private (is-valid-doc-hash (doc-hash (buff 32)))
  (is-eq (len doc-hash) u32)
)

;; Read-only Functions
(define-read-only (get-document-info (doc-hash (buff 32)))
  (ok (map-get? notarized-documents { doc-hash: doc-hash }))
)

(define-read-only (verify-document (doc-hash (buff 32)))
  (match (map-get? notarized-documents { doc-hash: doc-hash })
    doc (ok {
      valid: (and (not (get revoked doc)) (> (get expiry doc) block-height)),
      notary: (get notary doc),
      timestamp: (get timestamp doc),
      expiry: (get expiry doc)
    })
    (ok { valid: false, notary: contract-owner, timestamp: u0, expiry: u0 })
  )
)

(define-read-only (is-document-valid (doc-hash (buff 32)))
  (match (map-get? notarized-documents { doc-hash: doc-hash })
    doc (ok (and (not (get revoked doc)) (> (get expiry doc) block-height)))
    (ok false)
  )
)

(define-read-only (get-notary-info (notary principal))
  (ok (map-get? authorized-notaries { notary: notary }))
)

(define-read-only (get-user-document-count (owner principal))
  (ok (default-to u0 (get count (map-get? user-doc-count { owner: owner }))))
)

(define-read-only (get-user-document (owner principal) (doc-id uint))
  (ok (map-get? user-documents { owner: owner, doc-id: doc-id }))
)

(define-read-only (get-notarization-fee)
  (ok (var-get notarization-fee))
)

(define-read-only (get-total-notarizations)
  (ok (var-get total-notarizations))
)

(define-read-only (get-notary-reputation (notary principal))
  (ok (map-get? notary-reputation { notary: notary }))
)

(define-read-only (get-contract-status)
  (ok (var-get contract-active))
)

;; Public Functions
(define-public (register-notary (license-number (string-ascii 64)))
  (begin
    (asserts! (is-contract-active) err-unauthorized)
    (asserts! (is-valid-license license-number) err-invalid-input)
    (asserts! (is-none (map-get? authorized-notaries { notary: tx-sender })) err-already-exists)
    (ok (map-set authorized-notaries
      { notary: tx-sender }
      {
        active: true,
        total-notarizations: u0,
        registration-time: block-height,
        license-number: license-number
      }
    ))
  )
)

(define-public (notarize-document 
  (doc-hash (buff 32))
  (owner principal)
  (expiry-blocks uint)
  (metadata (string-ascii 256))
  (witnesses (list 5 principal)))
  (let
    (
      (fee (var-get notarization-fee))
      (current-count (default-to u0 (get count (map-get? user-doc-count { owner: owner }))))
    )
    (asserts! (is-contract-active) err-unauthorized)
    (asserts! (is-authorized-notary tx-sender) err-invalid-notary)
    (asserts! (is-valid-doc-hash doc-hash) err-invalid-input)
    (asserts! (is-valid-expiry expiry-blocks) err-invalid-expiry)
    (asserts! (is-none (map-get? notarized-documents { doc-hash: doc-hash })) err-already-exists)
    (try! (stx-transfer? fee owner contract-owner))
    (map-set notarized-documents
      { doc-hash: doc-hash }
      {
        notary: tx-sender,
        owner: owner,
        timestamp: block-height,
        expiry: (+ block-height expiry-blocks),
        metadata: metadata,
        revoked: false,
        witnesses: witnesses
      }
    )
    (map-set user-documents
      { owner: owner, doc-id: current-count }
      { doc-hash: doc-hash }
    )
    (map-set user-doc-count
      { owner: owner }
      { count: (+ current-count u1) }
    )
    (increment-notarization-count tx-sender)
    (var-set total-notarizations (+ (var-get total-notarizations) u1))
    (ok doc-hash)
  )
)

(define-public (revoke-document (doc-hash (buff 32)))
  (let ((doc (unwrap! (map-get? notarized-documents { doc-hash: doc-hash }) err-not-found)))
    (asserts! (is-contract-active) err-unauthorized)
    (asserts! (is-valid-doc-hash doc-hash) err-invalid-input)
    (asserts! (or (is-eq tx-sender (get owner doc)) (is-eq tx-sender (get notary doc))) err-unauthorized)
    (asserts! (not (get revoked doc)) err-revoked)
    (ok (map-set notarized-documents
      { doc-hash: doc-hash }
      (merge doc { revoked: true })
    ))
  )
)

(define-public (extend-expiry (doc-hash (buff 32)) (additional-blocks uint))
  (let
    (
      (doc (unwrap! (map-get? notarized-documents { doc-hash: doc-hash }) err-not-found))
      (fee (/ (var-get notarization-fee) u2))
      (new-expiry (+ (get expiry doc) additional-blocks))
    )
    (asserts! (is-contract-active) err-unauthorized)
    (asserts! (is-valid-doc-hash doc-hash) err-invalid-input)
    (asserts! (is-valid-expiry additional-blocks) err-invalid-expiry)
    (asserts! (is-eq tx-sender (get owner doc)) err-unauthorized)
    (asserts! (not (get revoked doc)) err-revoked)
    (asserts! (<= new-expiry (+ block-height (var-get max-expiry-blocks))) err-invalid-expiry)
    (try! (stx-transfer? fee tx-sender contract-owner))
    (ok (map-set notarized-documents
      { doc-hash: doc-hash }
      (merge doc { expiry: new-expiry })
    ))
  )
)

(define-public (rate-notary (notary principal) (score uint))
  (let
    (
      (current-rep (default-to { score: u0, total-votes: u0 } (map-get? notary-reputation { notary: notary })))
      (new-total (+ (get total-votes current-rep) u1))
      (new-score (/ (+ (* (get score current-rep) (get total-votes current-rep)) score) new-total))
    )
    (asserts! (is-contract-active) err-unauthorized)
    (asserts! (is-some (map-get? authorized-notaries { notary: notary })) err-invalid-notary)
    (asserts! (is-authorized-notary notary) err-invalid-notary)
    (asserts! (<= score u100) err-invalid-input)
    (ok (map-set notary-reputation
      { notary: notary }
      { score: new-score, total-votes: new-total }
    ))
  )
)

(define-public (deactivate-notary (notary principal))
  (let ((notary-info (unwrap! (map-get? authorized-notaries { notary: notary }) err-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-notaries
      { notary: notary }
      (merge notary-info { active: false })
    ))
  )
)

(define-public (reactivate-notary (notary principal))
  (let ((notary-info (unwrap! (map-get? authorized-notaries { notary: notary }) err-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-notaries
      { notary: notary }
      (merge notary-info { active: true })
    ))
  )
)

(define-public (update-notarization-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-fee u0) err-invalid-fee)
    (ok (var-set notarization-fee new-fee))
  )
)

(define-public (update-max-expiry (new-max uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-max u0) err-invalid-input)
    (ok (var-set max-expiry-blocks new-max))
  )
)

(define-public (toggle-contract-status)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set contract-active (not (var-get contract-active))))
  )
)

(define-public (withdraw-fees (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> amount u0) err-invalid-input)
    (as-contract (stx-transfer? amount tx-sender recipient))
  )
)