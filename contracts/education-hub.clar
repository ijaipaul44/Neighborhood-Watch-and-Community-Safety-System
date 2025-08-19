;; Neighborhood Watch Community Education Hub Contract
;; Manages safety education programs, training sessions, and community engagement

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u500))
(define-constant ERR-INVALID-INPUT (err u501))
(define-constant ERR-PROGRAM-NOT-FOUND (err u502))
(define-constant ERR-SESSION-NOT-FOUND (err u503))
(define-constant ERR-ALREADY-ENROLLED (err u504))
(define-constant ERR-SESSION-FULL (err u505))
(define-constant ERR-RESOURCE-NOT-FOUND (err u506))
(define-constant ERR-INSUFFICIENT-PROGRESS (err u507))
(define-constant ERR-CERTIFICATION-EXISTS (err u508))

;; Data Variables
(define-data-var program-counter uint u0)
(define-data-var session-counter uint u0)
(define-data-var resource-counter uint u0)
(define-data-var contract-active bool true)
(define-data-var min-completion-rate uint u80) ;; 80% minimum for certification

;; Data Maps
(define-map education-programs
  { program-id: uint }
  {
    title: (string-ascii 200),
    description-hash: (buff 32),
    category: (string-ascii 50),
    difficulty-level: uint,
    duration-hours: uint,
    prerequisites: (list 5 uint),
    learning-objectives: (buff 32),
    certification-available: bool,
    active: bool,
    created-by: principal,
    created-time: uint
  }
)

(define-map training-sessions
  { session-id: uint }
  {
    program-id: uint,
    instructor: principal,
    title: (string-ascii 200),
    scheduled-time: uint,
    duration-minutes: uint,
    max-participants: uint,
    current-enrollment: uint,
    location-hash: (buff 32),
    session-type: (string-ascii 30),
    materials-hash: (optional (buff 32)),
    status: (string-ascii 20),
    completion-rate: uint
  }
)

(define-map session-enrollments
  { session-id: uint, participant: principal }
  {
    enrolled-time: uint,
    attendance-status: (string-ascii 20),
    completion-score: (optional uint),
    feedback-hash: (optional (buff 32)),
    certificate-earned: bool
  }
)

(define-map educational-resources
  { resource-id: uint }
  {
    title: (string-ascii 200),
    resource-type: (string-ascii 30),
    content-hash: (buff 32),
    category: (string-ascii 50),
    access-level: uint,
    download-count: uint,
    rating-sum: uint,
    rating-count: uint,
    uploaded-by: principal,
    upload-time: uint,
    active: bool
  }
)

(define-map user-progress
  { user: principal, program-id: uint }
  {
    enrollment-date: uint,
    sessions-completed: uint,
    total-sessions: uint,
    completion-percentage: uint,
    current-level: uint,
    achievements: (list 10 (string-ascii 50)),
    last-activity: uint
  }
)

(define-map certifications
  { user: principal, program-id: uint }
  {
    earned-date: uint,
    certificate-hash: (buff 32),
    validity-period: uint,
    instructor: principal,
    final-score: uint,
    renewal-required: bool
  }
)

(define-map instructors
  { instructor: principal }
  {
    name: (string-ascii 100),
    specializations: (list 5 (string-ascii 50)),
    qualification-level: uint,
    sessions-taught: uint,
    average-rating: uint,
    active: bool,
    certified-date: uint
  }
)

(define-map community-achievements
  { achievement-id: (string-ascii 50) }
  {
    title: (string-ascii 100),
    description: (string-ascii 300),
    requirements-hash: (buff 32),
    points-value: uint,
    category: (string-ascii 50),
    rarity: (string-ascii 20),
    active: bool
  }
)

;; Authorization Functions
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-certified-instructor (instructor principal))
  (default-to false
    (get active (map-get? instructors { instructor: instructor }))
  )
)

(define-private (is-program-coordinator (user principal))
  (or (is-contract-owner) (is-certified-instructor user))
)

;; Program Management Functions
(define-public (create-education-program
  (title (string-ascii 200))
  (description-hash (buff 32))
  (category (string-ascii 50))
  (difficulty-level uint)
  (duration-hours uint)
  (prerequisites (list 5 uint))
  (learning-objectives (buff 32))
  (certification-available bool)
)
  (let
    (
      (program-id (+ (var-get program-counter) u1))
      (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
    )
    (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
    (asserts! (is-program-coordinator tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (and (> difficulty-level u0) (<= difficulty-level u5)) ERR-INVALID-INPUT)
    (asserts! (> duration-hours u0) ERR-INVALID-INPUT)
    (asserts! (> (len title) u0) ERR-INVALID-INPUT)

    (map-set education-programs
      { program-id: program-id }
      {
        title: title,
        description-hash: description-hash,
        category: category,
        difficulty-level: difficulty-level,
        duration-hours: duration-hours,
        prerequisites: prerequisites,
        learning-objectives: learning-objectives,
        certification-available: certification-available,
        active: true,
        created-by: tx-sender,
        created-time: current-time
      }
    )

    (var-set program-counter program-id)
    (ok program-id)
  )
)

(define-public (schedule-training-session
  (program-id uint)
  (title (string-ascii 200))
  (scheduled-time uint)
  (duration-minutes uint)
  (max-participants uint)
  (location-hash (buff 32))
  (session-type (string-ascii 30))
)
  (let
    (
      (session-id (+ (var-get session-counter) u1))
      (program (unwrap! (map-get? education-programs { program-id: program-id }) ERR-PROGRAM-NOT-FOUND))
    )
    (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
    (asserts! (is-certified-instructor tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (get active program) ERR-PROGRAM-NOT-FOUND)
    (asserts! (> duration-minutes u0) ERR-INVALID-INPUT)
    (asserts! (> max-participants u0) ERR-INVALID-INPUT)

    (map-set training-sessions
      { session-id: session-id }
      {
        program-id: program-id,
        instructor: tx-sender,
        title: title,
        scheduled-time: scheduled-time,
        duration-minutes: duration-minutes,
        max-participants: max-participants,
        current-enrollment: u0,
        location-hash: location-hash,
        session-type: session-type,
        materials-hash: none,
        status: "scheduled",
        completion-rate: u0
      }
    )

    (var-set session-counter session-id)
    (ok session-id)
  )
)

(define-public (enroll-in-session (session-id uint))
  (let
    (
      (session (unwrap! (map-get? training-sessions { session-id: session-id }) ERR-SESSION-NOT-FOUND))
      (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
      (existing-enrollment (map-get? session-enrollments { session-id: session-id, participant: tx-sender }))
    )
    (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
    (asserts! (is-none existing-enrollment) ERR-ALREADY-ENROLLED)
    (asserts! (< (get current-enrollment session) (get max-participants session)) ERR-SESSION-FULL)
    (asserts! (is-eq (get status session) "scheduled") ERR-SESSION-NOT-FOUND)

    (map-set session-enrollments
      { session-id: session-id, participant: tx-sender }
      {
        enrolled-time: current-time,
        attendance-status: "enrolled",
        completion-score: none,
        feedback-hash: none,
        certificate-earned: false
      }
    )

    ;; Update session enrollment count
    (map-set training-sessions
      { session-id: session-id }
      (merge session { current-enrollment: (+ (get current-enrollment session) u1) })
    )

    ;; Initialize or update user progress
    (let
      (
        (program-id (get program-id session))
        (existing-progress (map-get? user-progress { user: tx-sender, program-id: program-id }))
      )
      (if (is-none existing-progress)
        (map-set user-progress
          { user: tx-sender, program-id: program-id }
          {
            enrollment-date: current-time,
            sessions-completed: u0,
            total-sessions: u1,
            completion-percentage: u0,
            current-level: u1,
            achievements: (list),
            last-activity: current-time
          }
        )
        (let
          (
            (progress (unwrap-panic existing-progress))
          )
          (map-set user-progress
            { user: tx-sender, program-id: program-id }
            (merge progress {
              total-sessions: (+ (get total-sessions progress) u1),
              last-activity: current-time
            })
          )
        )
      )
    )

    (ok true)
  )
)

(define-public (complete-session
  (session-id uint)
  (participant principal)
  (completion-score uint)
  (attendance-status (string-ascii 20))
)
  (let
    (
      (session (unwrap! (map-get? training-sessions { session-id: session-id }) ERR-SESSION-NOT-FOUND))
      (enrollment (unwrap! (map-get? session-enrollments { session-id: session-id, participant: participant }) ERR-SESSION-NOT-FOUND))
    )
    (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq tx-sender (get instructor session)) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= completion-score u0) (<= completion-score u100)) ERR-INVALID-INPUT)

    (map-set session-enrollments
      { session-id: session-id, participant: participant }
      (merge enrollment {
        attendance-status: attendance-status,
        completion-score: (some completion-score),
        certificate-earned: (>= completion-score (var-get min-completion-rate))
      })
    )

    ;; Update user progress
    (let
      (
        (program-id (get program-id session))
        (progress (unwrap! (map-get? user-progress { user: participant, program-id: program-id }) ERR-PROGRAM-NOT-FOUND))
      )
      (if (>= completion-score (var-get min-completion-rate))
        (let
          (
            (new-completed (+ (get sessions-completed progress) u1))
            (new-percentage (/ (* new-completed u100) (get total-sessions progress)))
          )
          (map-set user-progress
            { user: participant, program-id: program-id }
            (merge progress {
              sessions-completed: new-completed,
              completion-percentage: new-percentage,
              last-activity: (unwrap-panic (get-block-info? time (- block-height u1)))
            })
          )

          ;; Check for program completion and certification eligibility
          (if (>= new-percentage u100)
            (award-certification participant program-id completion-score)
            (ok true)
          )
        )
        (ok true)
      )
    )
  )
)

;; Resource Management Functions
(define-public (upload-educational-resource
  (title (string-ascii 200))
  (resource-type (string-ascii 30))
  (content-hash (buff 32))
  (category (string-ascii 50))
  (access-level uint)
)
  (let
    (
      (resource-id (+ (var-get resource-counter) u1))
      (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
    )
    (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
    (asserts! (is-program-coordinator tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (and (> access-level u0) (<= access-level u5)) ERR-INVALID-INPUT)
    (asserts! (> (len title) u0) ERR-INVALID-INPUT)

    (map-set educational-resources
      { resource-id: resource-id }
      {
        title: title,
        resource-type: resource-type,
        content-hash: content-hash,
        category: category,
        access-level: access-level,
        download-count: u0,
        rating-sum: u0,
        rating-count: u0,
        uploaded-by: tx-sender,
        upload-time: current-time,
        active: true
      }
    )

    (var-set resource-counter resource-id)
    (ok resource-id)
  )
)

(define-public (rate-resource (resource-id uint) (rating uint))
  (let
    (
      (resource (unwrap! (map-get? educational-resources { resource-id: resource-id }) ERR-RESOURCE-NOT-FOUND))
    )
    (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
    (asserts! (and (> rating u0) (<= rating u5)) ERR-INVALID-INPUT)
    (asserts! (get active resource) ERR-RESOURCE-NOT-FOUND)

    (map-set educational-resources
      { resource-id: resource-id }
      (merge resource {
        rating-sum: (+ (get rating-sum resource) rating),
        rating-count: (+ (get rating-count resource) u1),
        download-count: (+ (get download-count resource) u1)
      })
    )
    (ok true)
  )
)

;; Certification Functions
(define-private (award-certification (user principal) (program-id uint) (final-score uint))
  (let
    (
      (program (unwrap! (map-get? education-programs { program-id: program-id }) ERR-PROGRAM-NOT-FOUND))
      (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
      (existing-cert (map-get? certifications { user: user, program-id: program-id }))
    )
    (if (and (get certification-available program) (is-none existing-cert))
      (begin
        (map-set certifications
          { user: user, program-id: program-id }
          {
            earned-date: current-time,
            certificate-hash: (sha256 (concat (unwrap-panic (to-consensus-buff? user)) (unwrap-panic (to-consensus-buff? program-id)))),
            validity-period: u31536000, ;; 1 year in seconds
            instructor: tx-sender,
            final-score: final-score,
            renewal-required: true
          }
        )
        (ok true)
      )
      (ok false)
    )
  )
)

;; Administrative Functions
(define-public (register-instructor
  (instructor principal)
  (name (string-ascii 100))
  (specializations (list 5 (string-ascii 50)))
  (qualification-level uint)
)
  (let
    (
      (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
    )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (and (> qualification-level u0) (<= qualification-level u5)) ERR-INVALID-INPUT)
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)

    (map-set instructors
      { instructor: instructor }
      {
        name: name,
        specializations: specializations,
        qualification-level: qualification-level,
        sessions-taught: u0,
        average-rating: u0,
        active: true,
        certified-date: current-time
      }
    )
    (ok true)
  )
)

(define-public (set-min-completion-rate (new-rate uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (and (> new-rate u0) (<= new-rate u100)) ERR-INVALID-INPUT)
    (var-set min-completion-rate new-rate)
    (ok true)
  )
)

(define-public (toggle-contract-status)
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (var-set contract-active (not (var-get contract-active)))
    (ok (var-get contract-active))
  )
)

;; Read-Only Functions
(define-read-only (get-education-program (program-id uint))
  (map-get? education-programs { program-id: program-id })
)

(define-read-only (get-training-session (session-id uint))
  (map-get? training-sessions { session-id: session-id })
)

(define-read-only (get-session-enrollment (session-id uint) (participant principal))
  (map-get? session-enrollments { session-id: session-id, participant: participant })
)

(define-read-only (get-educational-resource (resource-id uint))
  (map-get? educational-resources { resource-id: resource-id })
)

(define-read-only (get-user-progress (user principal) (program-id uint))
  (map-get? user-progress { user: user, program-id: program-id })
)

(define-read-only (get-certification (user principal) (program-id uint))
  (map-get? certifications { user: user, program-id: program-id })
)

(define-read-only (get-instructor-info (instructor principal))
  (map-get? instructors { instructor: instructor })
)

(define-read-only (get-program-count)
  (var-get program-counter)
)

(define-read-only (get-session-count)
  (var-get session-counter)
)

(define-read-only (get-resource-count)
  (var-get resource-counter)
)

(define-read-only (get-min-completion-rate)
  (var-get min-completion-rate)
)

(define-read-only (is-contract-active)
  (var-get contract-active)
)
