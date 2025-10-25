;; Opportunity Scanner Contract
;; Job board scraping, company research, salary benchmarking, application autofill

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-invalid-salary (err u105))

;; Data Variables
(define-data-var job-id-nonce uint u0)
(define-data-var company-id-nonce uint u0)
(define-data-var total-jobs-posted uint u0)
(define-data-var total-companies uint u0)

;; Job Status Constants
(define-constant status-active u1)
(define-constant status-closed u2)
(define-constant status-filled u3)
(define-constant status-archived u4)

;; Data Maps
(define-map jobs
  { job-id: uint }
  {
    title: (string-ascii 100),
    company-id: uint,
    description: (string-utf8 500),
    location: (string-ascii 50),
    salary-min: uint,
    salary-max: uint,
    status: uint,
    posted-by: principal,
    posted-at: uint,
    applicant-count: uint
  }
)

(define-map companies
  { company-id: uint }
  {
    name: (string-ascii 100),
    industry: (string-ascii 50),
    size: (string-ascii 20),
    website: (string-ascii 100),
    description: (string-utf8 300),
    added-by: principal,
    rating: uint
  }
)

(define-map salary-benchmarks
  { position: (string-ascii 100), location: (string-ascii 50) }
  {
    min-salary: uint,
    max-salary: uint,
    avg-salary: uint,
    data-points: uint,
    last-updated: uint
  }
)

(define-map user-profiles
  { user: principal }
  {
    full-name: (string-ascii 100),
    email: (string-ascii 100),
    phone: (string-ascii 20),
    resume-url: (string-ascii 200),
    skills: (string-utf8 300),
    experience-years: uint
  }
)

(define-map job-applications
  { job-id: uint, applicant: principal }
  {
    applied-at: uint,
    auto-filled: bool,
    status: (string-ascii 20)
  }
)

(define-map company-reviews
  { company-id: uint, reviewer: principal }
  {
    rating: uint,
    review-text: (string-utf8 500),
    reviewed-at: uint,
    helpful-count: uint
  }
)

;; Read-only functions
(define-read-only (get-job (job-id uint))
  (ok (map-get? jobs { job-id: job-id }))
)

(define-read-only (get-company (company-id uint))
  (ok (map-get? companies { company-id: company-id }))
)

(define-read-only (get-user-profile (user principal))
  (ok (map-get? user-profiles { user: user }))
)

(define-read-only (get-salary-benchmark (position (string-ascii 100)) (location (string-ascii 50)))
  (ok (map-get? salary-benchmarks { position: position, location: location }))
)

(define-read-only (get-total-jobs)
  (ok (var-get total-jobs-posted))
)

(define-read-only (get-total-companies)
  (ok (var-get total-companies))
)

(define-read-only (get-application-status (job-id uint) (applicant principal))
  (ok (map-get? job-applications { job-id: job-id, applicant: applicant }))
)

(define-read-only (get-company-review (company-id uint) (reviewer principal))
  (ok (map-get? company-reviews { company-id: company-id, reviewer: reviewer }))
)

(define-read-only (is-job-active (job-id uint))
  (match (map-get? jobs { job-id: job-id })
    job (ok (is-eq (get status job) status-active))
    (err err-not-found)
  )
)

;; Public functions
(define-public (add-job-opportunity 
  (title (string-ascii 100))
  (company-id uint)
  (description (string-utf8 500))
  (location (string-ascii 50))
  (salary-min uint)
  (salary-max uint))
  (let
    (
      (new-job-id (+ (var-get job-id-nonce) u1))
    )
    (asserts! (> salary-max salary-min) err-invalid-salary)
    (map-set jobs
      { job-id: new-job-id }
      {
        title: title,
        company-id: company-id,
        description: description,
        location: location,
        salary-min: salary-min,
        salary-max: salary-max,
        status: status-active,
        posted-by: tx-sender,
        posted-at: stacks-block-height,
        applicant-count: u0
      }
    )
    (var-set job-id-nonce new-job-id)
    (var-set total-jobs-posted (+ (var-get total-jobs-posted) u1))
    (ok new-job-id)
  )
)

(define-public (update-job-status (job-id uint) (new-status uint))
  (let
    (
      (job (unwrap! (map-get? jobs { job-id: job-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get posted-by job)) err-unauthorized)
    (asserts! (or (is-eq new-status status-active)
                  (or (is-eq new-status status-closed)
                      (or (is-eq new-status status-filled)
                          (is-eq new-status status-archived)))) err-invalid-status)
    (map-set jobs
      { job-id: job-id }
      (merge job { status: new-status })
    )
    (ok true)
  )
)

(define-public (add-company
  (name (string-ascii 100))
  (industry (string-ascii 50))
  (size (string-ascii 20))
  (website (string-ascii 100))
  (description (string-utf8 300)))
  (let
    (
      (new-company-id (+ (var-get company-id-nonce) u1))
    )
    (map-set companies
      { company-id: new-company-id }
      {
        name: name,
        industry: industry,
        size: size,
        website: website,
        description: description,
        added-by: tx-sender,
        rating: u0
      }
    )
    (var-set company-id-nonce new-company-id)
    (var-set total-companies (+ (var-get total-companies) u1))
    (ok new-company-id)
  )
)

(define-public (log-salary-data
  (position (string-ascii 100))
  (location (string-ascii 50))
  (min-salary uint)
  (max-salary uint)
  (avg-salary uint))
  (begin
    (asserts! (and (> max-salary min-salary) (>= avg-salary min-salary) (<= avg-salary max-salary)) err-invalid-salary)
    (match (map-get? salary-benchmarks { position: position, location: location })
      existing-data
        (map-set salary-benchmarks
          { position: position, location: location }
          {
            min-salary: (if (< min-salary (get min-salary existing-data)) min-salary (get min-salary existing-data)),
            max-salary: (if (> max-salary (get max-salary existing-data)) max-salary (get max-salary existing-data)),
            avg-salary: (/ (+ avg-salary (get avg-salary existing-data)) u2),
            data-points: (+ (get data-points existing-data) u1),
            last-updated: stacks-block-height
          }
        )
      (map-set salary-benchmarks
        { position: position, location: location }
        {
          min-salary: min-salary,
          max-salary: max-salary,
          avg-salary: avg-salary,
          data-points: u1,
          last-updated: stacks-block-height
        }
      )
    )
    (ok true)
  )
)

(define-public (create-user-profile
  (full-name (string-ascii 100))
  (email (string-ascii 100))
  (phone (string-ascii 20))
  (resume-url (string-ascii 200))
  (skills (string-utf8 300))
  (experience-years uint))
  (begin
    (map-set user-profiles
      { user: tx-sender }
      {
        full-name: full-name,
        email: email,
        phone: phone,
        resume-url: resume-url,
        skills: skills,
        experience-years: experience-years
      }
    )
    (ok true)
  )
)

(define-public (apply-to-job (job-id uint) (auto-filled bool))
  (let
    (
      (job (unwrap! (map-get? jobs { job-id: job-id }) err-not-found))
      (profile (unwrap! (map-get? user-profiles { user: tx-sender }) err-unauthorized))
    )
    (asserts! (is-eq (get status job) status-active) err-invalid-status)
    (map-set job-applications
      { job-id: job-id, applicant: tx-sender }
      {
        applied-at: stacks-block-height,
        auto-filled: auto-filled,
        status: "pending"
      }
    )
    (map-set jobs
      { job-id: job-id }
      (merge job { applicant-count: (+ (get applicant-count job) u1) })
    )
    (ok true)
  )
)

(define-public (add-company-review
  (company-id uint)
  (rating uint)
  (review-text (string-utf8 500)))
  (begin
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-status)
    (asserts! (is-some (map-get? companies { company-id: company-id })) err-not-found)
    (map-set company-reviews
      { company-id: company-id, reviewer: tx-sender }
      {
        rating: rating,
        review-text: review-text,
        reviewed-at: stacks-block-height,
        helpful-count: u0
      }
    )
    (ok true)
  )
)

(define-public (update-user-profile
  (full-name (string-ascii 100))
  (email (string-ascii 100))
  (phone (string-ascii 20))
  (resume-url (string-ascii 200))
  (skills (string-utf8 300))
  (experience-years uint))
  (begin
    (asserts! (is-some (map-get? user-profiles { user: tx-sender })) err-not-found)
    (map-set user-profiles
      { user: tx-sender }
      {
        full-name: full-name,
        email: email,
        phone: phone,
        resume-url: resume-url,
        skills: skills,
        experience-years: experience-years
      }
    )
    (ok true)
  )
)

