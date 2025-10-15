;; RentShield - Rental Deposit Escrow Contract
;; A simple contract for holding rental deposits until lease end and inspection

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-lease-active (err u104))
(define-constant err-lease-ended (err u105))
(define-constant err-insufficient-funds (err u106))
(define-constant err-already-completed (err u107))

;; Data Variables
(define-data-var next-lease-id uint u1)

;; Data Maps
(define-map leases
  uint
  {
    tenant: principal,
    landlord: principal,
    deposit-amount: uint,
    lease-end-block: uint,
    inspection-complete: bool,
    funds-released: bool
  }
)

(define-map tenant-leases principal (list 20 uint))

;; Read-only functions
(define-read-only (get-lease (lease-id uint))
  (map-get? leases lease-id)
)

(define-read-only (get-tenant-leases (tenant principal))
  (default-to (list) (map-get? tenant-leases tenant))
)

(define-read-only (get-next-lease-id)
  (var-get next-lease-id)
)

;; Public functions

;; Create a new lease and lock deposit
(define-public (create-lease (tenant principal) (landlord principal) (deposit-amount uint) (lease-duration-blocks uint))
  (let
    (
      (lease-id (var-get next-lease-id))
      (lease-end (+ stacks-block-height lease-duration-blocks))
    )
    ;; Verify sender is tenant
    (asserts! (is-eq tx-sender tenant) err-unauthorized)
    
    ;; Transfer deposit to contract
    (try! (stx-transfer? deposit-amount tenant (as-contract tx-sender)))
    
    ;; Create lease record
    (map-set leases lease-id {
      tenant: tenant,
      landlord: landlord,
      deposit-amount: deposit-amount,
      lease-end-block: lease-end,
      inspection-complete: false,
      funds-released: false
    })
    
    ;; Add lease to tenant's list
    (map-set tenant-leases tenant 
      (unwrap-panic (as-max-len? (append (get-tenant-leases tenant) lease-id) u20))
    )
    
    ;; Increment lease ID
    (var-set next-lease-id (+ lease-id u1))
    
    (ok lease-id)
  )
)

;; Landlord marks inspection as complete
(define-public (complete-inspection (lease-id uint))
  (let
    (
      (lease (unwrap! (map-get? leases lease-id) err-not-found))
    )
    ;; Verify sender is landlord
    (asserts! (is-eq tx-sender (get landlord lease)) err-unauthorized)
    
    ;; Verify lease has ended
    (asserts! (>= stacks-block-height (get lease-end-block lease)) err-lease-active)
    
    ;; Verify not already completed
    (asserts! (not (get inspection-complete lease)) err-already-completed)
    
    ;; Mark inspection complete
    (map-set leases lease-id (merge lease { inspection-complete: true }))
    
    (ok true)
  )
)

;; Release full deposit to tenant (no damages)
(define-public (release-deposit-to-tenant (lease-id uint))
  (let
    (
      (lease (unwrap! (map-get? leases lease-id) err-not-found))
    )
    ;; Verify sender is landlord
    (asserts! (is-eq tx-sender (get landlord lease)) err-unauthorized)
    
    ;; Verify inspection is complete
    (asserts! (get inspection-complete lease) err-lease-active)
    
    ;; Verify not already released
    (asserts! (not (get funds-released lease)) err-already-completed)
    
    ;; Transfer deposit back to tenant
    (try! (as-contract (stx-transfer? (get deposit-amount lease) tx-sender (get tenant lease))))
    
    ;; Mark as released
    (map-set leases lease-id (merge lease { funds-released: true }))
    
    (ok true)
  )
)

;; Release deposit with deductions for damages
(define-public (release-deposit-with-deduction (lease-id uint) (tenant-amount uint) (landlord-amount uint))
  (let
    (
      (lease (unwrap! (map-get? leases lease-id) err-not-found))
      (total-amount (+ tenant-amount landlord-amount))
    )
    ;; Verify sender is landlord
    (asserts! (is-eq tx-sender (get landlord lease)) err-unauthorized)
    
    ;; Verify inspection is complete
    (asserts! (get inspection-complete lease) err-lease-active)
    
    ;; Verify not already released
    (asserts! (not (get funds-released lease)) err-already-completed)
    
    ;; Verify amounts match deposit
    (asserts! (is-eq total-amount (get deposit-amount lease)) err-insufficient-funds)
    
    ;; Transfer amounts
    (try! (as-contract (stx-transfer? tenant-amount tx-sender (get tenant lease))))
    (try! (as-contract (stx-transfer? landlord-amount tx-sender (get landlord lease))))
    
    ;; Mark as released
    (map-set leases lease-id (merge lease { funds-released: true }))
    
    (ok true)
  )
)

;; Emergency release by tenant after extended delay
(define-public (emergency-release (lease-id uint))
  (let
    (
      (lease (unwrap! (map-get? leases lease-id) err-not-found))
      (grace-period u144) ;; ~1 day in blocks (assuming 10 min blocks)
    )
    ;; Verify sender is tenant
    (asserts! (is-eq tx-sender (get tenant lease)) err-unauthorized)
    
    ;; Verify lease ended + grace period has passed
    (asserts! (>= stacks-block-height (+ (get lease-end-block lease) grace-period)) err-lease-active)
    
    ;; Verify not already released
    (asserts! (not (get funds-released lease)) err-already-completed)
    
    ;; Transfer deposit back to tenant
    (try! (as-contract (stx-transfer? (get deposit-amount lease) tx-sender (get tenant lease))))
    
    ;; Mark as released
    (map-set leases lease-id (merge lease { funds-released: true, inspection-complete: true }))
    
    (ok true)
  )
)