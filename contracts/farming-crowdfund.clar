;; Farm Crowd Yield - Token-Powered Farming Input Crowdfunding
;; Communities back specific farmers and share yields

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-campaign-not-active (err u104))
(define-constant err-campaign-not-funded (err u105))
(define-constant err-goal-not-reached (err u106))
(define-constant err-already-finalized (err u107))
(define-constant err-deadline-passed (err u108))
(define-constant err-unauthorized (err u109))
(define-constant err-invalid-state (err u110))
(define-constant err-no-contribution (err u111))
(define-constant err-already-claimed (err u112))
(define-constant err-no-yield (err u113))
(define-constant err-below-minimum (err u114))
(define-constant err-goal-reached (err u115))
(define-constant err-cannot-cancel (err u116))
(define-constant err-transfer-failed (err u117))
(define-constant err-deadline-not-passed (err u118))
(define-constant err-invalid-params (err u119))

;; Campaign status enumeration
(define-constant status-funding u1)
(define-constant status-active u2)
(define-constant status-completed u3)
(define-constant status-cancelled u4)

;; Data Variables
(define-data-var campaign-counter uint u0)

;; Data Maps
(define-map campaigns
  uint
  {
    farmer: principal,
    title: (string-ascii 100),
    goal: uint,
    deadline: uint,
    min-contribution: uint,
    raised: uint,
    status: uint,
    yield-percentage: uint,
    total-yield: uint,
    created-at: uint
  }
)

(define-map contributions
  { campaign-id: uint, backer: principal }
  {
    amount: uint,
    claimed: bool,
    claim-amount: uint
  }
)

(define-map campaign-backers
  { campaign-id: uint, backer: principal }
  bool
)

(define-map backer-list
  uint
  (list 200 principal)
)

;; Private Functions
(define-private (is-valid-status (current-status uint) (new-status uint))
  (or
    (and (is-eq current-status status-funding) (is-eq new-status status-active))
    (and (is-eq current-status status-funding) (is-eq new-status status-cancelled))
    (and (is-eq current-status status-active) (is-eq new-status status-completed))
  )
)

(define-private (add-backer-to-list (campaign-id uint) (backer principal))
  (let
    (
      (current-list (default-to (list) (map-get? backer-list campaign-id)))
    )
    (map-set backer-list campaign-id (unwrap-panic (as-max-len? (append current-list backer) u200)))
  )
)

(define-private (calculate-proportional-share (contribution-amount uint) (total-raised uint) (total-yield uint))
  (if (is-eq total-raised u0)
    u0
    (/ (* contribution-amount total-yield) total-raised)
  )
)

;; Read-Only Functions
(define-read-only (get-campaign (campaign-id uint))
  (ok (map-get? campaigns campaign-id))
)

(define-read-only (get-contribution (campaign-id uint) (backer principal))
  (ok (map-get? contributions { campaign-id: campaign-id, backer: backer }))
)

(define-read-only (get-campaign-counter)
  (ok (var-get campaign-counter))
)

(define-read-only (get-backers (campaign-id uint))
  (ok (map-get? backer-list campaign-id))
)

(define-read-only (get-claimable-yield (campaign-id uint) (backer principal))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (contribution (unwrap! (map-get? contributions { campaign-id: campaign-id, backer: backer }) err-no-contribution))
    )
    (if (get claimed contribution)
      (ok u0)
      (ok (calculate-proportional-share (get amount contribution) (get raised campaign) (get total-yield campaign)))
    )
  )
)

(define-read-only (calculate-yield-share (contribution-amount uint) (total-raised uint) (total-yield uint))
  (ok (calculate-proportional-share contribution-amount total-raised total-yield))
)

(define-read-only (is-campaign-funded (campaign-id uint))
  (match (map-get? campaigns campaign-id)
    campaign (ok (>= (get raised campaign) (get goal campaign)))
    err-not-found
  )
)

(define-read-only (is-deadline-passed (campaign-id uint) (current-height uint))
  (match (map-get? campaigns campaign-id)
    campaign (ok (>= current-height (get deadline campaign)))
    err-not-found
  )
)

(define-read-only (get-campaign-progress (campaign-id uint))
  (match (map-get? campaigns campaign-id)
    campaign 
      (let
        (
          (progress-percentage (if (> (get goal campaign) u0)
                                  (/ (* (get raised campaign) u100) (get goal campaign))
                                  u0))
        )
        (ok {
          raised: (get raised campaign),
          goal: (get goal campaign),
          percentage: progress-percentage,
          remaining: (if (> (get goal campaign) (get raised campaign))
                        (- (get goal campaign) (get raised campaign))
                        u0)
        })
      )
    err-not-found
  )
)

;; Public Functions
(define-public (create-campaign 
  (title (string-ascii 100))
  (goal uint)
  (duration uint)
  (min-contribution uint)
  (yield-percentage uint)
)
  (let
    (
      (campaign-id (+ (var-get campaign-counter) u1))
      (deadline (+ stacks-block-height duration))
    )
    (asserts! (> goal u0) err-invalid-amount)
    (asserts! (> duration u0) err-invalid-params)
    (asserts! (> min-contribution u0) err-invalid-amount)
    (asserts! (and (> yield-percentage u0) (<= yield-percentage u100)) err-invalid-params)
    
    (map-set campaigns
      campaign-id
      {
        farmer: tx-sender,
        title: title,
        goal: goal,
        deadline: deadline,
        min-contribution: min-contribution,
        raised: u0,
        status: status-funding,
        yield-percentage: yield-percentage,
        total-yield: u0,
        created-at: stacks-block-height
      }
    )
    
    (var-set campaign-counter campaign-id)
    (ok campaign-id)
  )
)

(define-public (back-campaign (campaign-id uint) (amount uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (existing-contribution (map-get? contributions { campaign-id: campaign-id, backer: tx-sender }))
      (current-amount (match existing-contribution
                        contrib (get amount contrib)
                        u0))
      (new-amount (+ current-amount amount))
      (new-raised (+ (get raised campaign) amount))
      (is-new-backer (is-none (map-get? campaign-backers { campaign-id: campaign-id, backer: tx-sender })))
    )
    (asserts! (is-eq (get status campaign) status-funding) err-campaign-not-active)
    (asserts! (< stacks-block-height (get deadline campaign)) err-deadline-passed)
    (asserts! (>= amount (get min-contribution campaign)) err-below-minimum)
    (asserts! (<= new-raised (get goal campaign)) err-goal-reached)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Transfer STX from backer to contract
    (unwrap! (stx-transfer? amount tx-sender (as-contract tx-sender)) err-transfer-failed)
    
    ;; Update contribution
    (map-set contributions
      { campaign-id: campaign-id, backer: tx-sender }
      {
        amount: new-amount,
        claimed: false,
        claim-amount: u0
      }
    )
    
    ;; Add to backer list if new
    (if is-new-backer
      (begin
        (map-set campaign-backers { campaign-id: campaign-id, backer: tx-sender } true)
        (add-backer-to-list campaign-id tx-sender)
      )
      true
    )
    
    ;; Update campaign
    (map-set campaigns
      campaign-id
      (merge campaign { raised: new-raised })
    )
    
    (ok new-raised)
  )
)

(define-public (finalize-campaign (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get farmer campaign)) err-unauthorized)
    (asserts! (is-eq (get status campaign) status-funding) err-invalid-state)
    (asserts! (>= (get raised campaign) (get goal campaign)) err-goal-not-reached)
    
    ;; Transfer funds to farmer
    (unwrap! (as-contract (stx-transfer? (get raised campaign) tx-sender (get farmer campaign))) err-transfer-failed)
    
    ;; Update status to active
    (map-set campaigns
      campaign-id
      (merge campaign { status: status-active })
    )
    
    (ok true)
  )
)

(define-public (deposit-yield (campaign-id uint) (yield-amount uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get farmer campaign)) err-unauthorized)
    (asserts! (is-eq (get status campaign) status-active) err-invalid-state)
    (asserts! (> yield-amount u0) err-invalid-amount)
    
    ;; Transfer yield from farmer to contract
    (unwrap! (stx-transfer? yield-amount tx-sender (as-contract tx-sender)) err-transfer-failed)
    
    ;; Update campaign with yield and mark completed
    (map-set campaigns
      campaign-id
      (merge campaign { 
        total-yield: (+ (get total-yield campaign) yield-amount),
        status: status-completed
      })
    )
    
    (ok yield-amount)
  )
)

(define-public (claim-yield (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (contribution (unwrap! (map-get? contributions { campaign-id: campaign-id, backer: tx-sender }) err-no-contribution))
      (yield-share (calculate-proportional-share (get amount contribution) (get raised campaign) (get total-yield campaign)))
    )
    (asserts! (is-eq (get status campaign) status-completed) err-invalid-state)
    (asserts! (not (get claimed contribution)) err-already-claimed)
    (asserts! (> (get total-yield campaign) u0) err-no-yield)
    (asserts! (> yield-share u0) err-invalid-amount)
    
    ;; Transfer yield share to backer
    (unwrap! (as-contract (stx-transfer? yield-share tx-sender tx-sender)) err-transfer-failed)
    
    ;; Mark as claimed
    (map-set contributions
      { campaign-id: campaign-id, backer: tx-sender }
      (merge contribution { 
        claimed: true,
        claim-amount: yield-share
      })
    )
    
    (ok yield-share)
  )
)

(define-public (cancel-campaign (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get farmer campaign)) err-unauthorized)
    (asserts! (is-eq (get status campaign) status-funding) err-cannot-cancel)
    (asserts! (< (get raised campaign) (get goal campaign)) err-goal-reached)
    
    ;; Update status to cancelled
    (map-set campaigns
      campaign-id
      (merge campaign { status: status-cancelled })
    )
    
    (ok true)
  )
)

(define-public (refund-contribution (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
      (contribution (unwrap! (map-get? contributions { campaign-id: campaign-id, backer: tx-sender }) err-no-contribution))
      (refund-amount (get amount contribution))
    )
    ;; Can refund if cancelled OR if deadline passed and goal not reached
    (asserts! 
      (or 
        (is-eq (get status campaign) status-cancelled)
        (and 
          (is-eq (get status campaign) status-funding)
          (>= stacks-block-height (get deadline campaign))
          (< (get raised campaign) (get goal campaign))
        )
      )
      err-invalid-state
    )
    (asserts! (> refund-amount u0) err-invalid-amount)
    (asserts! (not (get claimed contribution)) err-already-claimed)
    
    ;; Transfer refund to backer
    (unwrap! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)) err-transfer-failed)
    
    ;; Mark as claimed to prevent double refund
    (map-set contributions
      { campaign-id: campaign-id, backer: tx-sender }
      (merge contribution { claimed: true })
    )
    
    (ok refund-amount)
  )
)

(define-public (emergency-cancel (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get farmer campaign)) err-unauthorized)
    (asserts! (or (is-eq (get status campaign) status-funding) (is-eq (get status campaign) status-active)) err-invalid-state)
    
    ;; Update status to cancelled
    (map-set campaigns
      campaign-id
      (merge campaign { status: status-cancelled })
    )
    
    (ok true)
  )
)

