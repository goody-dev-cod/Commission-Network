;; Multi-Level Referral Rewards System
;; A tiered incentive platform enabling users to earn rewards through a hierarchical referral network spanning up to five levels of depth

(define-constant contract-owner tx-sender)
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-DUPLICATE-REGISTRATION (err u101))
(define-constant ERR-UNREGISTERED-USER (err u102))
(define-constant ERR-INVALID-REFERRAL-CODE (err u103))
(define-constant ERR-SELF-REFERRAL-PROHIBITED (err u104))
(define-constant ERR-CIRCULAR-REFERRAL-DETECTED (err u105))
(define-constant ERR-INSUFFICIENT-BALANCE (err u106))
(define-constant ERR-INVALID-TRANSACTION-AMOUNT (err u107))
(define-constant ERR-REFERRAL-CODE-IN-USE (err u108))
(define-constant ERR-INVALID-PERCENTAGE-VALUE (err u109))
(define-constant ERR-CONTRACT-SUSPENDED (err u110))
(define-constant ERR-INVALID-TIER-LEVEL (err u111))
(define-constant ERR-INVALID-PRINCIPAL-ADDRESS (err u112))
(define-constant ERR-INVALID-THRESHOLD-VALUE (err u113))

(define-constant maximum-referral-depth u5)
(define-constant maximum-code-character-length u20)
(define-constant minimum-code-character-length u3)
(define-constant maximum-activity-threshold-limit u1000000000000)
(define-constant minimum-activity-threshold-limit u1)

(define-data-var is-contract-suspended bool false)
(define-data-var registered-users-count uint u0)
(define-data-var cumulative-rewards-distributed uint u0)
(define-data-var minimum-qualifying-transaction-amount uint u1000000)

(define-map participant-profiles
  { participant-address: principal }
  {
    unique-referral-identifier: (string-ascii 20),
    upstream-referrer-address: (optional principal),
    registration-block-height: uint,
    downstream-referrals-count: uint,
    accumulated-reward-total: uint,
    account-active-status: bool
  }
)

(define-map referral-identifier-registry
  { referral-identifier: (string-ascii 20) }
  { associated-participant-address: principal }
)

(define-map tier-reward-percentages
  { tier-depth-level: uint }
  { reward-percentage-basis-points: uint }
)

(define-map referral-connection-records
  { upstream-participant: principal, downstream-participant: principal }
  {
    connection-established-block: uint,
    total-rewards-transferred: uint,
    connection-is-active: bool
  }
)

(define-map administrative-permissions
  { administrator-address: principal }
  { permission-active-status: bool }
)

(define-private (verify-administrative-access (participant-address principal))
  (or 
    (is-eq participant-address contract-owner)
    (default-to false (get permission-active-status (map-get? administrative-permissions { administrator-address: participant-address })))
  )
)

(define-private (verify-contract-operational-status)
  (not (var-get is-contract-suspended))
)

(define-private (validate-principal-address (address-to-validate principal))
  (and
    (not (is-eq address-to-validate (as-contract tx-sender)))
    true
  )
)

(define-private (validate-referral-identifier-format (identifier-to-check (string-ascii 20)))
  (and
    (>= (len identifier-to-check) minimum-code-character-length)
    (<= (len identifier-to-check) maximum-code-character-length)
  )
)

(define-private (check-referral-identifier-availability (identifier-to-check (string-ascii 20)))
  (is-some (map-get? referral-identifier-registry { referral-identifier: identifier-to-check }))
)

(define-private (validate-threshold-amount (threshold-value uint))
  (and
    (>= threshold-value minimum-activity-threshold-limit)
    (<= threshold-value maximum-activity-threshold-limit)
  )
)

(define-private (generate-default-referral-identifier (participant-address principal))
  "REFCODE"
)

(define-private (compute-tier-based-reward (transaction-amount uint) (tier-level uint))
  (match (map-get? tier-reward-percentages { tier-depth-level: tier-level })
    tier-configuration (/ (* transaction-amount (get reward-percentage-basis-points tier-configuration)) u10000)
    u0
  )
)

(define-private (validate-referrer-principal (referrer-principal principal) (new-participant principal))
  (and
    (validate-principal-address referrer-principal)
    (is-some (map-get? participant-profiles { participant-address: referrer-principal }))
    (not (is-eq new-participant referrer-principal))
    (not (detect-circular-referral-pattern new-participant referrer-principal))
  )
)

(define-private (detect-circular-referral-pattern (new-participant-address principal) (proposed-referrer-address principal))
  (let (
    (first-tier-referrer (match (map-get? participant-profiles { participant-address: proposed-referrer-address })
               profile-data (get upstream-referrer-address profile-data)
               none))
    (second-tier-referrer (match first-tier-referrer 
               first-ref (match (map-get? participant-profiles { participant-address: first-ref })
                       profile-data (get upstream-referrer-address profile-data)
                       none)
               none))
    (third-tier-referrer (match second-tier-referrer 
               second-ref (match (map-get? participant-profiles { participant-address: second-ref })
                       profile-data (get upstream-referrer-address profile-data)
                       none)
               none))
    (fourth-tier-referrer (match third-tier-referrer 
               third-ref (match (map-get? participant-profiles { participant-address: third-ref })
                       profile-data (get upstream-referrer-address profile-data)
                       none)
               none))
    (fifth-tier-referrer (match fourth-tier-referrer 
               fourth-ref (match (map-get? participant-profiles { participant-address: fourth-ref })
                       profile-data (get upstream-referrer-address profile-data)
                       none)
               none))
  )
    (or
      (is-eq (some new-participant-address) first-tier-referrer)
      (is-eq (some new-participant-address) second-tier-referrer)
      (is-eq (some new-participant-address) third-tier-referrer)
      (is-eq (some new-participant-address) fourth-tier-referrer)
      (is-eq (some new-participant-address) fifth-tier-referrer)
    )
  )
)

(define-private (transfer-reward-to-referrer (referrer-address principal) (referred-participant-address principal) (reward-amount uint) (tier-level uint))
  (begin
    (map-set participant-profiles
      { participant-address: referrer-address }
      (merge 
        (unwrap-panic (map-get? participant-profiles { participant-address: referrer-address }))
        { accumulated-reward-total: (+ (get accumulated-reward-total (unwrap-panic (map-get? participant-profiles { participant-address: referrer-address }))) reward-amount) }
      )
    )
    (match (map-get? referral-connection-records { upstream-participant: referrer-address, downstream-participant: referred-participant-address })
      existing-connection (map-set referral-connection-records
        { upstream-participant: referrer-address, downstream-participant: referred-participant-address }
        (merge existing-connection { total-rewards-transferred: (+ (get total-rewards-transferred existing-connection) reward-amount) })
      )
      (map-set referral-connection-records
        { upstream-participant: referrer-address, downstream-participant: referred-participant-address }
        {
          connection-established-block: burn-block-height,
          total-rewards-transferred: reward-amount,
          connection-is-active: true
        }
      )
    )
    (var-set cumulative-rewards-distributed (+ (var-get cumulative-rewards-distributed) reward-amount))
    (print {
      event: "reward-disbursed",
      recipient-referrer: referrer-address,
      source-participant: referred-participant-address,
      reward-amount: reward-amount,
      referral-tier: tier-level,
      block-height: burn-block-height
    })
    (ok reward-amount)
  )
)

(define-private (propagate-rewards-through-network (initiating-participant principal) (transaction-amount uint))
  (let (
    (first-tier-referrer (match (map-get? participant-profiles { participant-address: initiating-participant })
                        profile-data (get upstream-referrer-address profile-data)
                        none))
    (second-tier-referrer (match first-tier-referrer 
                        first-ref (match (map-get? participant-profiles { participant-address: first-ref })
                                profile-data (get upstream-referrer-address profile-data)
                                none)
                        none))
    (third-tier-referrer (match second-tier-referrer 
                        second-ref (match (map-get? participant-profiles { participant-address: second-ref })
                                profile-data (get upstream-referrer-address profile-data)
                                none)
                        none))
    (fourth-tier-referrer (match third-tier-referrer 
                        third-ref (match (map-get? participant-profiles { participant-address: third-ref })
                                profile-data (get upstream-referrer-address profile-data)
                                none)
                        none))
    (fifth-tier-referrer (match fourth-tier-referrer 
                        fourth-ref (match (map-get? participant-profiles { participant-address: fourth-ref })
                                profile-data (get upstream-referrer-address profile-data)
                                none)
                        none))
    (first-tier-reward (compute-tier-based-reward transaction-amount u1))
    (second-tier-reward (compute-tier-based-reward transaction-amount u2))
    (third-tier-reward (compute-tier-based-reward transaction-amount u3))
    (fourth-tier-reward (compute-tier-based-reward transaction-amount u4))
    (fifth-tier-reward (compute-tier-based-reward transaction-amount u5))
  )
    (begin
      (match first-tier-referrer
        first-ref (begin
          (if (and (get account-active-status (unwrap-panic (map-get? participant-profiles { participant-address: first-ref }))) (> first-tier-reward u0))
            (unwrap-panic (transfer-reward-to-referrer first-ref initiating-participant first-tier-reward u1))
            u0
          )
          (match second-tier-referrer
            second-ref (begin
              (if (and (get account-active-status (unwrap-panic (map-get? participant-profiles { participant-address: second-ref }))) (> second-tier-reward u0))
                (unwrap-panic (transfer-reward-to-referrer second-ref initiating-participant second-tier-reward u2))
                u0
              )
              (match third-tier-referrer
                third-ref (begin
                  (if (and (get account-active-status (unwrap-panic (map-get? participant-profiles { participant-address: third-ref }))) (> third-tier-reward u0))
                    (unwrap-panic (transfer-reward-to-referrer third-ref initiating-participant third-tier-reward u3))
                    u0
                  )
                  (match fourth-tier-referrer
                    fourth-ref (begin
                      (if (and (get account-active-status (unwrap-panic (map-get? participant-profiles { participant-address: fourth-ref }))) (> fourth-tier-reward u0))
                        (unwrap-panic (transfer-reward-to-referrer fourth-ref initiating-participant fourth-tier-reward u4))
                        u0
                      )
                      (match fifth-tier-referrer
                        fifth-ref (if (and (get account-active-status (unwrap-panic (map-get? participant-profiles { participant-address: fifth-ref }))) (> fifth-tier-reward u0))
                          (unwrap-panic (transfer-reward-to-referrer fifth-ref initiating-participant fifth-tier-reward u5))
                          u0
                        )
                        u0
                      )
                    )
                    u0
                  )
                )
                u0
              )
            )
            u0
          )
        )
        u0
      )
      (ok true)
    )
  )
)

(define-public (enroll-new-participant (desired-referral-identifier (string-ascii 20)) (referrer-identifier-code (optional (string-ascii 20))))
  (begin
    (asserts! (verify-contract-operational-status) ERR-CONTRACT-SUSPENDED)
    (asserts! (validate-principal-address tx-sender) ERR-INVALID-PRINCIPAL-ADDRESS)
    (asserts! (is-none (map-get? participant-profiles { participant-address: tx-sender })) ERR-DUPLICATE-REGISTRATION)
    (asserts! (validate-referral-identifier-format desired-referral-identifier) ERR-INVALID-REFERRAL-CODE)
    (asserts! (not (check-referral-identifier-availability desired-referral-identifier)) ERR-REFERRAL-CODE-IN-USE)
    (let (
      (resolved-referrer-address
        (match referrer-identifier-code
          provided-code (begin
            (asserts! (check-referral-identifier-availability provided-code) ERR-INVALID-REFERRAL-CODE)
            (let (
              (referrer-lookup (unwrap! (map-get? referral-identifier-registry { referral-identifier: provided-code }) ERR-INVALID-REFERRAL-CODE))
              (referrer-principal (get associated-participant-address referrer-lookup))
            )
              (asserts! (validate-referrer-principal referrer-principal tx-sender) ERR-CIRCULAR-REFERRAL-DETECTED)
              (some referrer-principal)
            )
          )
          none
        )
      )
      ;; Additional validation: verify resolved-referrer-address is safe to use
      (validated-referrer-address
        (match resolved-referrer-address
          referrer-addr (begin
            ;; Ensure the referrer exists and is active
            (asserts! (is-some (map-get? participant-profiles { participant-address: referrer-addr })) ERR-INVALID-REFERRAL-CODE)
            (asserts! (validate-principal-address referrer-addr) ERR-INVALID-PRINCIPAL-ADDRESS)
            (some referrer-addr)
          )
          none
        )
      )
    )
      (map-set participant-profiles
        { participant-address: tx-sender }
        {
          unique-referral-identifier: desired-referral-identifier,
          upstream-referrer-address: validated-referrer-address,
          registration-block-height: burn-block-height,
          downstream-referrals-count: u0,
          accumulated-reward-total: u0,
          account-active-status: true
        }
      )
      (map-set referral-identifier-registry
        { referral-identifier: desired-referral-identifier }
        { associated-participant-address: tx-sender }
      )
      (match validated-referrer-address
        referrer-principal (map-set participant-profiles
          { participant-address: referrer-principal }
          (merge 
            (unwrap-panic (map-get? participant-profiles { participant-address: referrer-principal }))
            { downstream-referrals-count: (+ (get downstream-referrals-count (unwrap-panic (map-get? participant-profiles { participant-address: referrer-principal }))) u1) }
          )
        )
        true
      )
      (var-set registered-users-count (+ (var-get registered-users-count) u1))
      (print {
        event: "participant-enrolled",
        participant-address: tx-sender,
        referral-identifier: desired-referral-identifier,
        referrer-address: validated-referrer-address,
        block-height: burn-block-height
      })
      (ok true)
    )
  )
)

(define-public (modify-participant-status (target-participant-address principal) (new-active-status bool))
  (begin
    (asserts! (verify-administrative-access tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-principal-address target-participant-address) ERR-INVALID-PRINCIPAL-ADDRESS)
    (match (map-get? participant-profiles { participant-address: target-participant-address })
      participant-record (begin
        (map-set participant-profiles
          { participant-address: target-participant-address }
          (merge participant-record { account-active-status: new-active-status })
        )
        (print {
          event: "participant-status-modified",
          participant-address: target-participant-address,
          new-status: new-active-status,
          administrator: tx-sender
        })
        (ok true)
      )
      ERR-UNREGISTERED-USER
    )
  )
)

(define-public (process-referral-rewards (participant-address principal) (transaction-value uint))
  (begin
    (asserts! (verify-contract-operational-status) ERR-CONTRACT-SUSPENDED)
    (asserts! (validate-principal-address participant-address) ERR-INVALID-PRINCIPAL-ADDRESS)
    (asserts! (> transaction-value u0) ERR-INVALID-TRANSACTION-AMOUNT)
    (match (map-get? participant-profiles { participant-address: participant-address })
      participant-record (begin
        (asserts! (get account-active-status participant-record) ERR-UNREGISTERED-USER)
        (propagate-rewards-through-network participant-address transaction-value)
      )
      ERR-UNREGISTERED-USER
    )
  )
)

(define-public (configure-tier-reward-percentage (tier-level uint) (percentage-basis-points uint))
  (begin
    (asserts! (verify-administrative-access tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (and (> tier-level u0) (<= tier-level maximum-referral-depth)) ERR-INVALID-TIER-LEVEL)
    (asserts! (<= percentage-basis-points u10000) ERR-INVALID-PERCENTAGE-VALUE)
    (map-set tier-reward-percentages
      { tier-depth-level: tier-level }
      { reward-percentage-basis-points: percentage-basis-points }
    )
    (print {
      event: "tier-percentage-configured",
      tier-level: tier-level,
      percentage-basis-points: percentage-basis-points,
      administrator: tx-sender
    })
    (ok true)
  )
)

(define-public (grant-administrative-privileges (new-administrator-address principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-principal-address new-administrator-address) ERR-INVALID-PRINCIPAL-ADDRESS)
    (asserts! (not (is-eq new-administrator-address contract-owner)) ERR-INVALID-PRINCIPAL-ADDRESS)
    (map-set administrative-permissions
      { administrator-address: new-administrator-address }
      { permission-active-status: true }
    )
    (print {
      event: "administrator-privileges-granted",
      new-administrator: new-administrator-address,
      granted-by: tx-sender
    })
    (ok true)
  )
)

(define-public (revoke-administrative-privileges (administrator-address principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-principal-address administrator-address) ERR-INVALID-PRINCIPAL-ADDRESS)
    (asserts! (not (is-eq administrator-address contract-owner)) ERR-INVALID-PRINCIPAL-ADDRESS)
    (map-set administrative-permissions
      { administrator-address: administrator-address }
      { permission-active-status: false }
    )
    (print {
      event: "administrator-privileges-revoked",
      revoked-administrator: administrator-address,
      revoked-by: tx-sender
    })
    (ok true)
  )
)

(define-public (toggle-contract-suspension-status (should-suspend bool))
  (begin
    (asserts! (verify-administrative-access tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (var-set is-contract-suspended should-suspend)
    (print {
      event: "contract-suspension-toggled",
      suspended: should-suspend,
      administrator: tx-sender
    })
    (ok true)
  )
)

(define-public (update-minimum-transaction-threshold (new-threshold-value uint))
  (begin
    (asserts! (verify-administrative-access tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (validate-threshold-amount new-threshold-value) ERR-INVALID-THRESHOLD-VALUE)
    (var-set minimum-qualifying-transaction-amount new-threshold-value)
    (print {
      event: "transaction-threshold-updated",
      new-threshold: new-threshold-value,
      administrator: tx-sender
    })
    (ok true)
  )
)

(define-read-only (retrieve-participant-profile (participant-address principal))
  (map-get? participant-profiles { participant-address: participant-address })
)

(define-read-only (lookup-participant-by-referral-code (referral-identifier (string-ascii 20)))
  (map-get? referral-identifier-registry { referral-identifier: referral-identifier })
)

(define-read-only (retrieve-tier-reward-configuration (tier-level uint))
  (map-get? tier-reward-percentages { tier-depth-level: tier-level })
)

(define-read-only (retrieve-referral-connection (upstream-participant principal) (downstream-participant principal))
  (map-get? referral-connection-records { upstream-participant: upstream-participant, downstream-participant: downstream-participant })
)

(define-read-only (verify-administrator-status (participant-address principal))
  (verify-administrative-access participant-address)
)

(define-read-only (retrieve-platform-statistics)
  {
    total-registered-participants: (var-get registered-users-count),
    cumulative-rewards-distributed: (var-get cumulative-rewards-distributed),
    contract-suspended-status: (var-get is-contract-suspended),
    minimum-transaction-threshold: (var-get minimum-qualifying-transaction-amount)
  }
)

(define-read-only (check-suspension-status)
  (var-get is-contract-suspended)
)

(define-read-only (trace-upstream-referral-network (participant-address principal))
  (let (
    (first-tier-referrer (match (map-get? participant-profiles { participant-address: participant-address })
                        profile-data (get upstream-referrer-address profile-data)
                        none))
    (second-tier-referrer (match first-tier-referrer 
                        first-ref (match (map-get? participant-profiles { participant-address: first-ref })
                                profile-data (get upstream-referrer-address profile-data)
                                none)
                        none))
    (third-tier-referrer (match second-tier-referrer 
                        second-ref (match (map-get? participant-profiles { participant-address: second-ref })
                                profile-data (get upstream-referrer-address profile-data)
                                none)
                        none))
    (fourth-tier-referrer (match third-tier-referrer 
                        third-ref (match (map-get? participant-profiles { participant-address: third-ref })
                                profile-data (get upstream-referrer-address profile-data)
                                none)
                        none))
    (fifth-tier-referrer (match fourth-tier-referrer 
                        fourth-ref (match (map-get? participant-profiles { participant-address: fourth-ref })
                                profile-data (get upstream-referrer-address profile-data)
                                none)
                        none))
  )
    {
      tier-1-referrer: first-tier-referrer,
      tier-2-referrer: second-tier-referrer,
      tier-3-referrer: third-tier-referrer,
      tier-4-referrer: fourth-tier-referrer,
      tier-5-referrer: fifth-tier-referrer
    }
  )
)

(map-set tier-reward-percentages { tier-depth-level: u1 } { reward-percentage-basis-points: u1000 })
(map-set tier-reward-percentages { tier-depth-level: u2 } { reward-percentage-basis-points: u500 })
(map-set tier-reward-percentages { tier-depth-level: u3 } { reward-percentage-basis-points: u300 })
(map-set tier-reward-percentages { tier-depth-level: u4 } { reward-percentage-basis-points: u200 })
(map-set tier-reward-percentages { tier-depth-level: u5 } { reward-percentage-basis-points: u100 })