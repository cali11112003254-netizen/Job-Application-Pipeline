;; Candidacy Manager Contract
;; Resume tailoring, cover letter generation, follow-up reminders, interview prep

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-data (err u203))
(define-constant err-already-exists (err u204))
(define-constant err-invalid-status (err u205))

;; Application Status Constants
(define-constant app-status-draft u1)
(define-constant app-status-submitted u2)
(define-constant app-status-reviewing u3)
(define-constant app-status-interview u4)
(define-constant app-status-offer u5)
(define-constant app-status-rejected u6)
(define-constant app-status-accepted u7)

;; Data Variables
(define-data-var application-id-nonce uint u0)
(define-data-var resume-version-nonce uint u0)
(define-data-var cover-letter-nonce uint u0)
(define-data-var interview-note-nonce uint u0)
(define-data-var total-applications uint u0)

;; Data Maps
(define-map applications
  { application-id: uint }
  {
    job-title: (string-ascii 100),
    company-name: (string-ascii 100),
    applicant: principal,
    status: uint,
    resume-version-id: uint,
    cover-letter-id: uint,
    submitted-at: uint,
    last-updated: uint,
    follow-up-date: uint,
    notes: (string-utf8 500)
  }
)

(define-map resume-versions
  { resume-id: uint }
  {
    owner: principal,
    title: (string-ascii 100),
    content-url: (string-ascii 200),
    tailored-for: (string-ascii 100),
    created-at: uint,
    version-number: uint
  }
)

(define-map cover-letters
  { letter-id: uint }
  {
    owner: principal,
    job-title: (string-ascii 100),
    company-name: (string-ascii 100),
    content-url: (string-ascii 200),
    created-at: uint,
    is-template: bool
  }
)

(define-map interview-notes
  { note-id: uint }
  {
    application-id: uint,
    interviewer: (string-ascii 100),
    interview-date: uint,
    notes: (string-utf8 1000),
    questions: (string-utf8 500),
    preparation-items: (string-utf8 500),
    created-by: principal
  }
)

(define-map follow-up-reminders
  { application-id: uint, reminder-date: uint }
  {
    message: (string-utf8 300),
    is-completed: bool,
    created-at: uint
  }
)

(define-map interview-schedules
  { application-id: uint, interview-round: uint }
  {
    scheduled-date: uint,
    interview-type: (string-ascii 50),
    duration: uint,
    location: (string-ascii 100),
    confirmed: bool
  }
)

;; Read-only functions
(define-read-only (get-application (application-id uint))
  (ok (map-get? applications { application-id: application-id }))
)

(define-read-only (get-resume-version (resume-id uint))
  (ok (map-get? resume-versions { resume-id: resume-id }))
)

(define-read-only (get-cover-letter (letter-id uint))
  (ok (map-get? cover-letters { letter-id: letter-id }))
)

(define-read-only (get-interview-note (note-id uint))
  (ok (map-get? interview-notes { note-id: note-id }))
)

(define-read-only (get-follow-up-reminder (application-id uint) (reminder-date uint))
  (ok (map-get? follow-up-reminders { application-id: application-id, reminder-date: reminder-date }))
)

(define-read-only (get-interview-schedule (application-id uint) (interview-round uint))
  (ok (map-get? interview-schedules { application-id: application-id, interview-round: interview-round }))
)

(define-read-only (get-total-applications)
  (ok (var-get total-applications))
)

(define-read-only (get-application-status-text (status uint))
  (ok
    (if (is-eq status app-status-draft) "Draft"
    (if (is-eq status app-status-submitted) "Submitted"
    (if (is-eq status app-status-reviewing) "Under Review"
    (if (is-eq status app-status-interview) "Interview Stage"
    (if (is-eq status app-status-offer) "Offer Received"
    (if (is-eq status app-status-rejected) "Rejected"
    (if (is-eq status app-status-accepted) "Accepted" "Unknown")))))))
  )
)

;; Public functions
(define-public (create-application
  (job-title (string-ascii 100))
  (company-name (string-ascii 100))
  (resume-version-id uint)
  (cover-letter-id uint)
  (notes (string-utf8 500)))
  (let
    (
      (new-app-id (+ (var-get application-id-nonce) u1))
    )
    (map-set applications
      { application-id: new-app-id }
      {
        job-title: job-title,
        company-name: company-name,
        applicant: tx-sender,
        status: app-status-draft,
        resume-version-id: resume-version-id,
        cover-letter-id: cover-letter-id,
        submitted-at: u0,
        last-updated: stacks-block-height,
        follow-up-date: u0,
        notes: notes
      }
    )
    (var-set application-id-nonce new-app-id)
    (var-set total-applications (+ (var-get total-applications) u1))
    (ok new-app-id)
  )
)

(define-public (update-application-status (application-id uint) (new-status uint))
  (let
    (
      (app (unwrap! (map-get? applications { application-id: application-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get applicant app)) err-unauthorized)
    (asserts! (and (>= new-status app-status-draft) (<= new-status app-status-accepted)) err-invalid-status)
    (map-set applications
      { application-id: application-id }
      (merge app {
        status: new-status,
        last-updated: stacks-block-height,
        submitted-at: (if (is-eq new-status app-status-submitted) stacks-block-height (get submitted-at app))
      })
    )
    (ok true)
  )
)

(define-public (store-resume-version
  (title (string-ascii 100))
  (content-url (string-ascii 200))
  (tailored-for (string-ascii 100))
  (version-number uint))
  (let
    (
      (new-resume-id (+ (var-get resume-version-nonce) u1))
    )
    (map-set resume-versions
      { resume-id: new-resume-id }
      {
        owner: tx-sender,
        title: title,
        content-url: content-url,
        tailored-for: tailored-for,
        created-at: stacks-block-height,
        version-number: version-number
      }
    )
    (var-set resume-version-nonce new-resume-id)
    (ok new-resume-id)
  )
)

(define-public (store-cover-letter
  (job-title (string-ascii 100))
  (company-name (string-ascii 100))
  (content-url (string-ascii 200))
  (is-template bool))
  (let
    (
      (new-letter-id (+ (var-get cover-letter-nonce) u1))
    )
    (map-set cover-letters
      { letter-id: new-letter-id }
      {
        owner: tx-sender,
        job-title: job-title,
        company-name: company-name,
        content-url: content-url,
        created-at: stacks-block-height,
        is-template: is-template
      }
    )
    (var-set cover-letter-nonce new-letter-id)
    (ok new-letter-id)
  )
)

(define-public (add-interview-note
  (application-id uint)
  (interviewer (string-ascii 100))
  (interview-date uint)
  (notes (string-utf8 1000))
  (questions (string-utf8 500))
  (preparation-items (string-utf8 500)))
  (let
    (
      (new-note-id (+ (var-get interview-note-nonce) u1))
      (app (unwrap! (map-get? applications { application-id: application-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get applicant app)) err-unauthorized)
    (map-set interview-notes
      { note-id: new-note-id }
      {
        application-id: application-id,
        interviewer: interviewer,
        interview-date: interview-date,
        notes: notes,
        questions: questions,
        preparation-items: preparation-items,
        created-by: tx-sender
      }
    )
    (var-set interview-note-nonce new-note-id)
    (ok new-note-id)
  )
)

(define-public (set-follow-up-reminder
  (application-id uint)
  (reminder-date uint)
  (message (string-utf8 300)))
  (let
    (
      (app (unwrap! (map-get? applications { application-id: application-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get applicant app)) err-unauthorized)
    (map-set follow-up-reminders
      { application-id: application-id, reminder-date: reminder-date }
      {
        message: message,
        is-completed: false,
        created-at: stacks-block-height
      }
    )
    (map-set applications
      { application-id: application-id }
      (merge app { follow-up-date: reminder-date })
    )
    (ok true)
  )
)

(define-public (complete-follow-up (application-id uint) (reminder-date uint))
  (let
    (
      (reminder (unwrap! (map-get? follow-up-reminders { application-id: application-id, reminder-date: reminder-date }) err-not-found))
      (app (unwrap! (map-get? applications { application-id: application-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get applicant app)) err-unauthorized)
    (map-set follow-up-reminders
      { application-id: application-id, reminder-date: reminder-date }
      (merge reminder { is-completed: true })
    )
    (ok true)
  )
)

(define-public (schedule-interview
  (application-id uint)
  (interview-round uint)
  (scheduled-date uint)
  (interview-type (string-ascii 50))
  (duration uint)
  (location (string-ascii 100)))
  (let
    (
      (app (unwrap! (map-get? applications { application-id: application-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get applicant app)) err-unauthorized)
    (map-set interview-schedules
      { application-id: application-id, interview-round: interview-round }
      {
        scheduled-date: scheduled-date,
        interview-type: interview-type,
        duration: duration,
        location: location,
        confirmed: false
      }
    )
    (ok true)
  )
)

(define-public (confirm-interview (application-id uint) (interview-round uint))
  (let
    (
      (schedule (unwrap! (map-get? interview-schedules { application-id: application-id, interview-round: interview-round }) err-not-found))
      (app (unwrap! (map-get? applications { application-id: application-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get applicant app)) err-unauthorized)
    (map-set interview-schedules
      { application-id: application-id, interview-round: interview-round }
      (merge schedule { confirmed: true })
    )
    (ok true)
  )
)

(define-public (update-application-notes (application-id uint) (new-notes (string-utf8 500)))
  (let
    (
      (app (unwrap! (map-get? applications { application-id: application-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get applicant app)) err-unauthorized)
    (map-set applications
      { application-id: application-id }
      (merge app { notes: new-notes, last-updated: stacks-block-height })
    )
    (ok true)
  )
)

