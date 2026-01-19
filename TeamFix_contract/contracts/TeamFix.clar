;; title: TeamFix
;; version: 1.0.0
;; summary: Emergency Response Team Effectiveness Scoring Protocol
;; description: A protocol that issues effectiveness scores to emergency response teams
;;              based on on-chain incident resolution times and performance metrics.

;; ========================================
;; Constants
;; ========================================

;; Contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_TEAM_NOT_FOUND (err u101))
(define-constant ERR_TEAM_ALREADY_EXISTS (err u102))
(define-constant ERR_INCIDENT_NOT_FOUND (err u103))
(define-constant ERR_INCIDENT_ALREADY_RESOLVED (err u104))
(define-constant ERR_INVALID_TEAM_ID (err u105))
(define-constant ERR_INVALID_SEVERITY (err u106))
(define-constant ERR_TEAM_NOT_ASSIGNED (err u107))

;; Severity levels (1-5, higher = more severe)
(define-constant SEVERITY_LOW u1)
(define-constant SEVERITY_MEDIUM u2)
(define-constant SEVERITY_HIGH u3)
(define-constant SEVERITY_CRITICAL u4)
(define-constant SEVERITY_EMERGENCY u5)

;; Scoring constants
(define-constant MAX_SCORE u1000)
(define-constant BASE_SCORE u500)
(define-constant TIME_PENALTY_FACTOR u10)
(define-constant SEVERITY_BONUS_MULTIPLIER u20)

;; ========================================
;; Data Variables
;; ========================================

;; Auto-incrementing counters
(define-data-var next-team-id uint u1)
(define-data-var next-incident-id uint u1)
(define-data-var total-incidents-resolved uint u0)

;; ========================================
;; Data Maps
;; ========================================

;; Team registry - stores team information
(define-map teams
    { team-id: uint }
    {
        name: (string-ascii 64),
        leader: principal,
        registered-at: uint,
        is-active: bool,
        total-incidents: uint,
        resolved-incidents: uint,
        effectiveness-score: uint,
        total-response-time: uint
    }
)

;; Principal to team-id mapping
(define-map team-by-leader
    { leader: principal }
    { team-id: uint }
)

;; Incident registry - stores incident information
(define-map incidents
    { incident-id: uint }
    {
        description: (string-ascii 256),
        severity: uint,
        reported-by: principal,
        reported-at: uint,
        assigned-team: (optional uint),
        assigned-at: (optional uint),
        resolved-at: (optional uint),
        is-resolved: bool,
        resolution-notes: (string-ascii 256)
    }
)

;; Team performance history (for detailed tracking)
(define-map team-incident-history
    { team-id: uint, incident-id: uint }
    {
        response-time: uint,
        score-earned: uint,
        severity: uint
    }
)

;; ========================================
;; Private Functions
;; ========================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT_OWNER)
)

;; Check if caller is team leader
(define-private (is-team-leader (team-id uint))
    (match (map-get? teams { team-id: team-id })
        team (is-eq tx-sender (get leader team))
        false
    )
)

;; Calculate effectiveness score based on response time and severity
(define-private (calculate-score (response-time uint) (severity uint))
    (let
        (
            ;; Base score adjusted by severity (higher severity = higher potential score)
            (severity-bonus (* severity SEVERITY_BONUS_MULTIPLIER))
            ;; Time penalty (longer response = lower score)
            (time-penalty (* response-time TIME_PENALTY_FACTOR))
            ;; Calculate raw score
            (raw-score (+ BASE_SCORE severity-bonus))
        )
        ;; Apply time penalty, ensuring score doesn't go below 0
        (if (> time-penalty raw-score)
            u0
            (- raw-score time-penalty)
        )
    )
)

;; Update team statistics after resolving an incident
(define-private (update-team-stats (team-id uint) (response-time uint) (score uint))
    (match (map-get? teams { team-id: team-id })
        team
        (let
            (
                (new-total-incidents (+ (get total-incidents team) u1))
                (new-resolved (+ (get resolved-incidents team) u1))
                (new-total-response-time (+ (get total-response-time team) response-time))
                ;; Calculate new average effectiveness score
                (current-total-score (* (get effectiveness-score team) (get resolved-incidents team)))
                (new-avg-score (/ (+ current-total-score score) new-resolved))
            )
            (map-set teams
                { team-id: team-id }
                (merge team {
                    total-incidents: new-total-incidents,
                    resolved-incidents: new-resolved,
                    effectiveness-score: new-avg-score,
                    total-response-time: new-total-response-time
                })
            )
            true
        )
        false
    )
)

;; ========================================
;; Public Functions
;; ========================================

;; Register a new emergency response team
(define-public (register-team (name (string-ascii 64)))
    (let
        (
            (team-id (var-get next-team-id))
            (caller tx-sender)
        )
        ;; Check if leader already has a team
        (asserts! (is-none (map-get? team-by-leader { leader: caller })) ERR_TEAM_ALREADY_EXISTS)

        ;; Create the team
        (map-set teams
            { team-id: team-id }
            {
                name: name,
                leader: caller,
                registered-at: stacks-block-height,
                is-active: true,
                total-incidents: u0,
                resolved-incidents: u0,
                effectiveness-score: BASE_SCORE,
                total-response-time: u0
            }
        )

        ;; Map leader to team
        (map-set team-by-leader
            { leader: caller }
            { team-id: team-id }
        )

        ;; Increment team counter
        (var-set next-team-id (+ team-id u1))

        (ok team-id)
    )
)

;; Report a new incident
(define-public (report-incident (description (string-ascii 256)) (severity uint))
    (let
        (
            (incident-id (var-get next-incident-id))
        )
        ;; Validate severity level
        (asserts! (and (>= severity SEVERITY_LOW) (<= severity SEVERITY_EMERGENCY)) ERR_INVALID_SEVERITY)

        ;; Create the incident
        (map-set incidents
            { incident-id: incident-id }
            {
                description: description,
                severity: severity,
                reported-by: tx-sender,
                reported-at: stacks-block-height,
                assigned-team: none,
                assigned-at: none,
                resolved-at: none,
                is-resolved: false,
                resolution-notes: ""
            }
        )

        ;; Increment incident counter
        (var-set next-incident-id (+ incident-id u1))

        (ok incident-id)
    )
)

;; Assign an incident to a team (only contract owner can assign)
(define-public (assign-incident (incident-id uint) (team-id uint))
    (let
        (
            (incident (unwrap! (map-get? incidents { incident-id: incident-id }) ERR_INCIDENT_NOT_FOUND))
            (team (unwrap! (map-get? teams { team-id: team-id }) ERR_TEAM_NOT_FOUND))
        )
        ;; Only contract owner can assign incidents
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
        ;; Cannot reassign resolved incidents
        (asserts! (not (get is-resolved incident)) ERR_INCIDENT_ALREADY_RESOLVED)
        ;; Team must be active
        (asserts! (get is-active team) ERR_TEAM_NOT_FOUND)

        ;; Update incident with assignment
        (map-set incidents
            { incident-id: incident-id }
            (merge incident {
                assigned-team: (some team-id),
                assigned-at: (some stacks-block-height)
            })
        )

        ;; Update team's total incidents count
        (map-set teams
            { team-id: team-id }
            (merge team {
                total-incidents: (+ (get total-incidents team) u1)
            })
        )

        (ok true)
    )
)

;; Resolve an incident (only assigned team leader can resolve)
(define-public (resolve-incident (incident-id uint) (resolution-notes (string-ascii 256)))
    (let
        (
            (incident (unwrap! (map-get? incidents { incident-id: incident-id }) ERR_INCIDENT_NOT_FOUND))
            (assigned-team-id (unwrap! (get assigned-team incident) ERR_TEAM_NOT_ASSIGNED))
            (assigned-block (unwrap! (get assigned-at incident) ERR_TEAM_NOT_ASSIGNED))
        )
        ;; Check if already resolved
        (asserts! (not (get is-resolved incident)) ERR_INCIDENT_ALREADY_RESOLVED)
        ;; Only team leader can resolve
        (asserts! (is-team-leader assigned-team-id) ERR_UNAUTHORIZED)

        (let
            (
                (response-time (- stacks-block-height assigned-block))
                (score (calculate-score response-time (get severity incident)))
            )
            ;; Update incident as resolved
            (map-set incidents
                { incident-id: incident-id }
                (merge incident {
                    resolved-at: (some stacks-block-height),
                    is-resolved: true,
                    resolution-notes: resolution-notes
                })
            )

            ;; Record in team's incident history
            (map-set team-incident-history
                { team-id: assigned-team-id, incident-id: incident-id }
                {
                    response-time: response-time,
                    score-earned: score,
                    severity: (get severity incident)
                }
            )

            ;; Update team statistics
            (update-team-stats assigned-team-id response-time score)

            ;; Update global counter
            (var-set total-incidents-resolved (+ (var-get total-incidents-resolved) u1))

            (ok { score: score, response-time: response-time })
        )
    )
)

;; Deactivate a team (only contract owner)
(define-public (deactivate-team (team-id uint))
    (let
        (
            (team (unwrap! (map-get? teams { team-id: team-id }) ERR_TEAM_NOT_FOUND))
        )
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)

        (map-set teams
            { team-id: team-id }
            (merge team { is-active: false })
        )

        (ok true)
    )
)

;; Reactivate a team (only contract owner)
(define-public (reactivate-team (team-id uint))
    (let
        (
            (team (unwrap! (map-get? teams { team-id: team-id }) ERR_TEAM_NOT_FOUND))
        )
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)

        (map-set teams
            { team-id: team-id }
            (merge team { is-active: true })
        )

        (ok true)
    )
)

;; ========================================
;; Read-Only Functions
;; ========================================

;; Get team information
(define-read-only (get-team (team-id uint))
    (map-get? teams { team-id: team-id })
)

;; Get team by leader principal
(define-read-only (get-team-by-leader (leader principal))
    (match (map-get? team-by-leader { leader: leader })
        team-mapping (map-get? teams { team-id: (get team-id team-mapping) })
        none
    )
)

;; Get team effectiveness score
(define-read-only (get-team-score (team-id uint))
    (match (map-get? teams { team-id: team-id })
        team (some (get effectiveness-score team))
        none
    )
)

;; Get incident information
(define-read-only (get-incident (incident-id uint))
    (map-get? incidents { incident-id: incident-id })
)

;; Get team's performance on a specific incident
(define-read-only (get-team-incident-performance (team-id uint) (incident-id uint))
    (map-get? team-incident-history { team-id: team-id, incident-id: incident-id })
)

;; Get team's average response time
(define-read-only (get-team-avg-response-time (team-id uint))
    (match (map-get? teams { team-id: team-id })
        team
        (if (> (get resolved-incidents team) u0)
            (some (/ (get total-response-time team) (get resolved-incidents team)))
            (some u0)
        )
        none
    )
)

;; Get total number of registered teams
(define-read-only (get-total-teams)
    (- (var-get next-team-id) u1)
)

;; Get total number of reported incidents
(define-read-only (get-total-incidents)
    (- (var-get next-incident-id) u1)
)

;; Get total number of resolved incidents
(define-read-only (get-total-resolved-incidents)
    (var-get total-incidents-resolved)
)

;; Check if a team is active
(define-read-only (is-team-active (team-id uint))
    (match (map-get? teams { team-id: team-id })
        team (get is-active team)
        false
    )
)

;; Get team's resolution rate (percentage)
(define-read-only (get-team-resolution-rate (team-id uint))
    (match (map-get? teams { team-id: team-id })
        team
        (if (> (get total-incidents team) u0)
            (some (/ (* (get resolved-incidents team) u100) (get total-incidents team)))
            (some u0)
        )
        none
    )
)

;; Calculate a hypothetical score for given parameters (useful for UI)
(define-read-only (calculate-hypothetical-score (response-time uint) (severity uint))
    (if (and (>= severity SEVERITY_LOW) (<= severity SEVERITY_EMERGENCY))
        (some (calculate-score response-time severity))
        none
    )
)
