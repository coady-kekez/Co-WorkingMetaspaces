;; title: Co-WorkingMetaspaces
;; version: 1.0.0
;; summary: Rent digital office environments for remote teams with collaboration tools
;; description: A smart contract that enables teams to rent virtual office spaces,
;; manage subscriptions, and access collaboration tools on the Stacks blockchain.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-insufficient-payment (err u104))
(define-constant err-space-unavailable (err u105))
(define-constant err-invalid-duration (err u106))
(define-constant err-rental-expired (err u107))

;; data vars
(define-data-var space-id-nonce uint u0)
(define-data-var rental-id-nonce uint u0)

;; data maps
;; Office space information
(define-map office-spaces
  { space-id: uint }
  {
    name: (string-ascii 50),
    description: (string-ascii 200),
    owner: principal,
    price-per-block: uint,
    capacity: uint,
    available: bool,
    collaboration-tools: (list 10 (string-ascii 30))
  }
)

;; Active rentals
(define-map rentals
  { rental-id: uint }
  {
    space-id: uint,
    renter: principal,
    team-members: (list 20 principal),
    start-block: uint,
    end-block: uint,
    total-paid: uint,
    active: bool
  }
)

;; Track rentals by space
(define-map space-rentals
  { space-id: uint }
  { current-rental-id: (optional uint) }
)

;; Track user's rentals
(define-map user-rentals
  { user: principal }
  { rental-ids: (list 50 uint) }
)

;; Access control for team members
(define-map team-access
  { rental-id: uint, member: principal }
  { has-access: bool }
)

;; public functions

;; Create a new office space
(define-public (create-office-space
    (name (string-ascii 50))
    (description (string-ascii 200))
    (price-per-block uint)
    (capacity uint)
    (collaboration-tools (list 10 (string-ascii 30))))
  (let
    (
      (new-space-id (+ (var-get space-id-nonce) u1))
    )
    (asserts! (> price-per-block u0) err-insufficient-payment)
    (asserts! (> capacity u0) err-invalid-duration)

    (map-set office-spaces
      { space-id: new-space-id }
      {
        name: name,
        description: description,
        owner: tx-sender,
        price-per-block: price-per-block,
        capacity: capacity,
        available: true,
        collaboration-tools: collaboration-tools
      }
    )

    (var-set space-id-nonce new-space-id)
    (ok new-space-id)
  )
)

;; Rent an office space
(define-public (rent-office-space
    (space-id uint)
    (duration-blocks uint)
    (team-members (list 20 principal)))
  (let
    (
      (space (unwrap! (map-get? office-spaces { space-id: space-id }) err-not-found))
      (new-rental-id (+ (var-get rental-id-nonce) u1))
      (total-cost (* (get price-per-block space) duration-blocks))
      (current-rental (map-get? space-rentals { space-id: space-id }))
      (current-height stacks-block-height)
    )
    ;; Validations
    (asserts! (get available space) err-space-unavailable)
    (asserts! (> duration-blocks u0) err-invalid-duration)
    (asserts! (<= (len team-members) (get capacity space)) err-space-unavailable)

    ;; Check if space is currently rented
    (match current-rental
      rental-info
        (match (get current-rental-id rental-info)
          existing-rental-id
            (let ((existing-rental (unwrap! (map-get? rentals { rental-id: existing-rental-id }) err-not-found)))
              (asserts! (or
                (not (get active existing-rental))
                (>= current-height (get end-block existing-rental))
              ) err-space-unavailable)
            )
          true
        )
      true
    )

    ;; Transfer payment to space owner
    (try! (stx-transfer? total-cost tx-sender (get owner space)))

    ;; Create rental record
    (map-set rentals
      { rental-id: new-rental-id }
      {
        space-id: space-id,
        renter: tx-sender,
        team-members: team-members,
        start-block: current-height,
        end-block: (+ current-height duration-blocks),
        total-paid: total-cost,
        active: true
      }
    )

    ;; Update space rental tracking
    (map-set space-rentals
      { space-id: space-id }
      { current-rental-id: (some new-rental-id) }
    )

    ;; Grant access to all team members
    (fold set-team-member-access-fold team-members new-rental-id)

    ;; Add rental to user's history
    (match (map-get? user-rentals { user: tx-sender })
      user-rental-data
        (map-set user-rentals
          { user: tx-sender }
          { rental-ids: (unwrap! (as-max-len? (append (get rental-ids user-rental-data) new-rental-id) u50) err-already-exists) }
        )
      (map-set user-rentals
        { user: tx-sender }
        { rental-ids: (list new-rental-id) }
      )
    )

    (var-set rental-id-nonce new-rental-id)
    (ok new-rental-id)
  )
)

;; Extend an existing rental
(define-public (extend-rental (rental-id uint) (additional-blocks uint))
  (let
    (
      (rental (unwrap! (map-get? rentals { rental-id: rental-id }) err-not-found))
      (space (unwrap! (map-get? office-spaces { space-id: (get space-id rental) }) err-not-found))
      (additional-cost (* (get price-per-block space) additional-blocks))
    )
    (asserts! (is-eq tx-sender (get renter rental)) err-unauthorized)
    (asserts! (get active rental) err-rental-expired)
    (asserts! (> additional-blocks u0) err-invalid-duration)

    ;; Transfer additional payment
    (try! (stx-transfer? additional-cost tx-sender (get owner space)))

    ;; Update rental
    (map-set rentals
      { rental-id: rental-id }
      (merge rental {
        end-block: (+ (get end-block rental) additional-blocks),
        total-paid: (+ (get total-paid rental) additional-cost)
      })
    )

    (ok true)
  )
)

;; End rental early
(define-public (end-rental (rental-id uint))
  (let
    (
      (rental (unwrap! (map-get? rentals { rental-id: rental-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get renter rental)) err-unauthorized)
    (asserts! (get active rental) err-rental-expired)

    (map-set rentals
      { rental-id: rental-id }
      (merge rental { active: false })
    )

    (ok true)
  )
)

;; Add team member to existing rental
(define-public (add-team-member (rental-id uint) (new-member principal))
  (let
    (
      (rental (unwrap! (map-get? rentals { rental-id: rental-id }) err-not-found))
      (space (unwrap! (map-get? office-spaces { space-id: (get space-id rental) }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get renter rental)) err-unauthorized)
    (asserts! (get active rental) err-rental-expired)
    (asserts! (< stacks-block-height (get end-block rental)) err-rental-expired)
    (asserts! (< (len (get team-members rental)) (get capacity space)) err-space-unavailable)

    ;; Update team members list
    (map-set rentals
      { rental-id: rental-id }
      (merge rental {
        team-members: (unwrap! (as-max-len? (append (get team-members rental) new-member) u20) err-space-unavailable)
      })
    )

    ;; Grant access to new member
    (map-set team-access
      { rental-id: rental-id, member: new-member }
      { has-access: true }
    )

    (ok true)
  )
)

;; Update office space availability
(define-public (toggle-space-availability (space-id uint))
  (let
    (
      (space (unwrap! (map-get? office-spaces { space-id: space-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner space)) err-unauthorized)

    (map-set office-spaces
      { space-id: space-id }
      (merge space { available: (not (get available space)) })
    )

    (ok true)
  )
)

;; Update office space price
(define-public (update-space-price (space-id uint) (new-price uint))
  (let
    (
      (space (unwrap! (map-get? office-spaces { space-id: space-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner space)) err-unauthorized)
    (asserts! (> new-price u0) err-insufficient-payment)

    (map-set office-spaces
      { space-id: space-id }
      (merge space { price-per-block: new-price })
    )

    (ok true)
  )
)

;; read only functions

;; Get office space details
(define-read-only (get-office-space (space-id uint))
  (ok (map-get? office-spaces { space-id: space-id }))
)

;; Get rental details
(define-read-only (get-rental (rental-id uint))
  (ok (map-get? rentals { rental-id: rental-id }))
)

;; Check if user has access to a rental
(define-read-only (check-access (rental-id uint) (user principal))
  (let
    (
      (rental (map-get? rentals { rental-id: rental-id }))
    )
    (match rental
      rental-data
        (ok (or
          (is-eq user (get renter rental-data))
          (is-some (index-of (get team-members rental-data) user))
        ))
      (ok false)
    )
  )
)

;; Check if rental is currently active and valid
(define-read-only (is-rental-active (rental-id uint))
  (let
    (
      (rental (map-get? rentals { rental-id: rental-id }))
    )
    (match rental
      rental-data
        (ok (and
          (get active rental-data)
          (< stacks-block-height (get end-block rental-data))
        ))
      (ok false)
    )
  )
)

;; Get user's rental history
(define-read-only (get-user-rentals (user principal))
  (ok (map-get? user-rentals { user: user }))
)

;; Get current space rental
(define-read-only (get-space-current-rental (space-id uint))
  (ok (map-get? space-rentals { space-id: space-id }))
)

;; Get total number of spaces created
(define-read-only (get-total-spaces)
  (ok (var-get space-id-nonce))
)

;; Get total number of rentals
(define-read-only (get-total-rentals)
  (ok (var-get rental-id-nonce))
)

;; private functions

;; Helper function to set team member access
(define-private (set-team-member-access (member principal) (rental-id uint))
  (begin
    (map-set team-access
      { rental-id: rental-id, member: member }
      { has-access: true }
    )
    true
  )
)

;; Fold helper to set team member access for all members
(define-private (set-team-member-access-fold (member principal) (rental-id uint))
  (begin
    (map-set team-access
      { rental-id: rental-id, member: member }
      { has-access: true }
    )
    rental-id
  )
)

;; Helper function to check if space is available for new rental
(define-private (is-space-available-for-rental (space-id uint))
  (let
    (
      (current-height stacks-block-height)
    )
    (match (map-get? space-rentals { space-id: space-id })
      rental-info
        (match (get current-rental-id rental-info)
          existing-rental-id
            (match (map-get? rentals { rental-id: existing-rental-id })
              existing-rental
                (or
                  (not (get active existing-rental))
                  (>= current-height (get end-block existing-rental))
                )
              true
            )
          true
        )
      true
    )
  )
)
