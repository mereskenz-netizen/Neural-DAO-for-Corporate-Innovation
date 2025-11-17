(define-data-var dao-owner principal tx-sender)

(define-data-var proposal-count uint u0)

(define-data-var voting-period uint u144)

(define-data-var quorum-threshold uint u1)

(define-data-var approval-bips uint u6000)

(define-map members
  { account: principal }
  { active: bool })

(define-map proposals
  { id: uint }
  { proposer: principal,
    title: (string-ascii 64),
    description: (string-utf8 256),
    created-height: uint,
    created-time: uint,
    start-height: uint,
    end-height: uint,
    for-votes: uint,
    against-votes: uint,
    abstain-votes: uint,
    executed: bool })

(define-map votes
  { id: uint, voter: principal }
  { choice: uint,
    weight: uint })

(define-constant err-unauthorized (err u100))
(define-constant err-not-member (err u101))
(define-constant err-proposal-not-found (err u102))
(define-constant err-voting-closed (err u103))
(define-constant err-already-voted (err u104))
(define-constant err-invalid-choice (err u105))
(define-constant err-executed (err u106))
(define-constant err-too-early (err u107))

(define-constant choice-for u1)
(define-constant choice-against u2)
(define-constant choice-abstain u3)

(define-read-only (get-dao-owner)
  (ok (var-get dao-owner)))

(define-public (set-dao-owner (new-owner principal))
  (if (is-eq tx-sender (var-get dao-owner))
      (begin
        (var-set dao-owner new-owner)
        (ok true))
      err-unauthorized))

(define-public (set-voting-params (new-voting-period uint) (new-quorum-threshold uint) (new-approval-bips uint))
  (if (is-eq tx-sender (var-get dao-owner))
      (begin
        (var-set voting-period new-voting-period)
        (var-set quorum-threshold new-quorum-threshold)
        (var-set approval-bips new-approval-bips)
        (ok true))
      err-unauthorized))

(define-read-only (get-voting-params)
  (ok { voting-period: (var-get voting-period),
        quorum-threshold: (var-get quorum-threshold),
        approval-bips: (var-get approval-bips) }))

(define-public (add-member (account principal))
  (if (is-eq tx-sender (var-get dao-owner))
      (begin
        (map-set members
          { account: account }
          { active: true })
        (ok true))
      err-unauthorized))

(define-public (remove-member (account principal))
  (if (is-eq tx-sender (var-get dao-owner))
      (begin
        (map-set members
          { account: account }
          { active: false })
        (ok true))
      err-unauthorized))

(define-read-only (is-member (account principal))
  (match (map-get? members { account: account }) member
    (ok (get active member))
    (ok false)))

(define-read-only (get-proposal-count)
  (ok (var-get proposal-count)))

(define-read-only (get-current-height)
  (ok stacks-block-height))

(define-read-only (get-current-time)
  (ok (default-to u0 (get-stacks-block-info? time stacks-block-height))))

(define-private (assert-member (account principal))
  (match (map-get? members { account: account }) member
    (if (get active member)
        (ok true)
        err-not-member)
    err-not-member))

(define-private (ensure-voting-open (proposal-id uint))
  (match (map-get? proposals { id: proposal-id }) proposal
    (if (and (>= stacks-block-height (get start-height proposal))
             (<= stacks-block-height (get end-height proposal)))
        (ok proposal)
        err-voting-closed)
    err-proposal-not-found))

(define-private (ensure-not-executed (proposal-id uint))
  (match (map-get? proposals { id: proposal-id }) proposal
    (if (get executed proposal)
        err-executed
        (ok proposal))
    err-proposal-not-found))

(define-private (get-voting-weight (account principal))
  u1)

(define-private (ensure-valid-choice (choice uint))
  (if (or (is-eq choice choice-for)
          (or (is-eq choice choice-against)
              (is-eq choice choice-abstain)))
      (ok true)
      err-invalid-choice))

(define-read-only (get-proposal (proposal-id uint))
  (match (map-get? proposals { id: proposal-id }) proposal
    (ok proposal)
    err-proposal-not-found))

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (match (map-get? votes { id: proposal-id, voter: voter }) vote
    (ok vote)
    err-proposal-not-found))

(define-public (submit-proposal (title (string-ascii 64)) (description (string-utf8 256)))
  (if (is-eq (unwrap! (assert-member tx-sender) err-not-member) true)
      (let
        ((next-id (+ (var-get proposal-count) u1))
         (created-height stacks-block-height)
         (created-time (default-to u0 (get-stacks-block-info? time stacks-block-height)))
         (start-height stacks-block-height)
         (end-height (+ stacks-block-height (var-get voting-period))))
        (begin
          (map-insert proposals
            { id: next-id }
            { proposer: tx-sender,
              title: title,
              description: description,
              created-height: created-height,
              created-time: created-time,
              start-height: start-height,
              end-height: end-height,
              for-votes: u0,
              against-votes: u0,
              abstain-votes: u0,
              executed: false })
          (var-set proposal-count next-id)
          (ok next-id)))
      err-not-member))

(define-public (cast-vote (proposal-id uint) (choice uint))
  (if (is-eq (unwrap! (assert-member tx-sender) err-not-member) true)
      (let
        ((proposal (unwrap! (ensure-voting-open proposal-id) err-voting-closed)))
        (if (is-eq (unwrap! (ensure-valid-choice choice) err-invalid-choice) true)
            (match (map-get? votes { id: proposal-id, voter: tx-sender }) existing
              err-already-voted
              (let
                ((weight (get-voting-weight tx-sender))
                 (for-v (get for-votes proposal))
                 (against-v (get against-votes proposal))
                 (abstain-v (get abstain-votes proposal))
                 (new-for (if (is-eq choice choice-for) (+ for-v weight) for-v))
                 (new-against (if (is-eq choice choice-against) (+ against-v weight) against-v))
                 (new-abstain (if (is-eq choice choice-abstain) (+ abstain-v weight) abstain-v)))
                (begin
                  (map-insert votes
                    { id: proposal-id, voter: tx-sender }
                    { choice: choice,
                      weight: weight })
                  (map-set proposals
                    { id: proposal-id }
                    { proposer: (get proposer proposal),
                      title: (get title proposal),
                      description: (get description proposal),
                      created-height: (get created-height proposal),
                      created-time: (get created-time proposal),
                      start-height: (get start-height proposal),
                      end-height: (get end-height proposal),
                      for-votes: new-for,
                      against-votes: new-against,
                      abstain-votes: new-abstain,
                      executed: (get executed proposal) })
                  (ok true))))
            err-invalid-choice))
      err-not-member))

(define-read-only (get-vote-choice (proposal-id uint) (voter principal))
  (match (map-get? votes { id: proposal-id, voter: voter }) vote
    (ok (get choice vote))
    err-proposal-not-found))

(define-read-only (get-vote-weight (proposal-id uint) (voter principal))
  (match (map-get? votes { id: proposal-id, voter: voter }) vote
    (ok (get weight vote))
    err-proposal-not-found))

(define-read-only (get-tallies (proposal-id uint))
  (match (map-get? proposals { id: proposal-id }) proposal
    (ok { for: (get for-votes proposal),
          against: (get against-votes proposal),
          abstain: (get abstain-votes proposal) })
    err-proposal-not-found))

(define-read-only (get-quorum-reached (proposal-id uint))
  (match (map-get? proposals { id: proposal-id }) proposal
    (let ((total (+ (+ (get for-votes proposal) (get against-votes proposal)) (get abstain-votes proposal))))
      (ok (>= total (var-get quorum-threshold))))
    err-proposal-not-found))

(define-read-only (get-approved (proposal-id uint))
  (match (map-get? proposals { id: proposal-id }) proposal
    (let
      ((for-v (get for-votes proposal))
       (against-v (get against-votes proposal))
       (total (+ for-v against-v)))
      (if (> total u0)
          (ok (>= (* for-v u10000) (* (var-get approval-bips) total)))
          (ok false)))
    err-proposal-not-found))

(define-public (execute-proposal (proposal-id uint))
  (let
    ((proposal (unwrap! (ensure-not-executed proposal-id) err-executed)))
    (if (> stacks-block-height (get end-height proposal))
        (if (and (unwrap! (get-quorum-reached proposal-id) err-too-early)
                 (unwrap! (get-approved proposal-id) err-too-early))
            (begin
              (map-set proposals
                { id: proposal-id }
                { proposer: (get proposer proposal),
                  title: (get title proposal),
                  description: (get description proposal),
                  created-height: (get created-height proposal),
                  created-time: (get created-time proposal),
                  start-height: (get start-height proposal),
                  end-height: (get end-height proposal),
                  for-votes: (get for-votes proposal),
                  against-votes: (get against-votes proposal),
                  abstain-votes: (get abstain-votes proposal),
                  executed: true })
              (ok true))
            err-too-early)
        err-too-early)))

(define-read-only (is-executed (proposal-id uint))
  (match (map-get? proposals { id: proposal-id }) proposal
    (ok (get executed proposal))
    err-proposal-not-found))

(define-read-only (get-config)
  (ok { owner: (var-get dao-owner),
        proposal-count: (var-get proposal-count),
        voting-period: (var-get voting-period),
        quorum-threshold: (var-get quorum-threshold),
        approval-bips: (var-get approval-bips) }))
