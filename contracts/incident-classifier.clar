;; Public Safety Incident Response System - Incident Classifier
;; Comprehensive emergency incident classification and response coordination system
;; Coordinates police, fire, EMS, and multi-agency emergency response

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INCIDENT-NOT-FOUND (err u101))
(define-constant ERR-INVALID-INPUT (err u102))
(define-constant ERR-RESOURCE-NOT-AVAILABLE (err u103))
(define-constant ERR-ALREADY-ASSIGNED (err u104))
(define-constant ERR-INVALID-STATUS (err u105))
(define-constant ERR-INSUFFICIENT-RESOURCES (err u106))
(define-constant ERR-UNAUTHORIZED-AGENCY (err u107))

;; Incident Types
(define-constant INCIDENT-FIRE u1)
(define-constant INCIDENT-MEDICAL u2)
(define-constant INCIDENT-POLICE u3)
(define-constant INCIDENT-TRAFFIC u4)
(define-constant INCIDENT-HAZMAT u5)
(define-constant INCIDENT-NATURAL-DISASTER u6)
(define-constant INCIDENT-MULTI-AGENCY u7)

;; Priority Levels
(define-constant PRIORITY-LOW u1)
(define-constant PRIORITY-MEDIUM u2)
(define-constant PRIORITY-HIGH u3)
(define-constant PRIORITY-CRITICAL u4)

;; Agency Types
(define-constant AGENCY-POLICE u1)
(define-constant AGENCY-FIRE u2)
(define-constant AGENCY-EMS u3)
(define-constant AGENCY-EMERGENCY-MANAGEMENT u4)
(define-constant AGENCY-HAZMAT u5)

;; Resource Types
(define-constant RESOURCE-POLICE-UNIT u1)
(define-constant RESOURCE-FIRE-ENGINE u2)
(define-constant RESOURCE-AMBULANCE u3)
(define-constant RESOURCE-HAZMAT-TEAM u4)
(define-constant RESOURCE-COMMAND-VEHICLE u5)
(define-constant RESOURCE-HELICOPTER u6)

;; Data Maps and Variables

;; Emergency incidents registry
(define-map incidents
  { incident-id: uint }
  {
    reporter: principal,
    incident-type: uint,
    priority: uint,
    location-latitude: int,
    location-longitude: int,
    address: (string-ascii 200),
    description: (string-ascii 500),
    reported-time: uint,
    dispatch-time: (optional uint),
    first-response-time: (optional uint),
    resolved-time: (optional uint),
    status: (string-ascii 30), ;; "reported", "dispatched", "responding", "on-scene", "resolved"
    estimated-resources: (list 10 uint),
    incident-commander: (optional principal)
  }
)

;; Emergency response agencies
(define-map agencies
  { agency: principal }
  {
    name: (string-ascii 100),
    agency-type: uint,
    jurisdiction: (string-ascii 100),
    contact-info: (string-ascii 200),
    active: bool,
    total-incidents-handled: uint,
    average-response-time: uint
  }
)

;; Emergency responder personnel and vehicles
(define-map responders
  { responder-id: uint }
  {
    agency: principal,
    resource-type: uint,
    identifier: (string-ascii 50), ;; call sign, unit number, etc.
    current-location-lat: int,
    current-location-lng: int,
    available: bool,
    capabilities: (list 10 uint),
    last-updated: uint,
    current-incident: (optional uint)
  }
)

;; Incident assignments and resource allocation
(define-map incident-assignments
  { incident-id: uint, responder-id: uint }
  {
    assigned-time: uint,
    dispatch-time: (optional uint),
    arrival-time: (optional uint),
    clear-time: (optional uint),
    assignment-status: (string-ascii 20), ;; "assigned", "dispatched", "en-route", "on-scene", "cleared"
    response-role: (string-ascii 50) ;; "primary", "backup", "support", "command"
  }
)

;; Response performance tracking
(define-map response-metrics
  { incident-id: uint }
  {
    total-responders: uint,
    first-response-time: uint, ;; minutes from report to first arrival
    full-response-time: uint, ;; minutes from report to all units on scene
    incident-duration: uint, ;; minutes from first arrival to resolution
    resources-used: (list 20 uint),
    cost-estimate: uint,
    outcome-rating: uint ;; 1-10 effectiveness rating
  }
)

;; Multi-agency coordination
(define-map mutual-aid
  { aid-id: uint }
  {
    requesting-agency: principal,
    responding-agency: principal,
    incident-id: uint,
    resource-type: uint,
    request-time: uint,
    response-time: (optional uint),
    status: (string-ascii 20) ;; "requested", "approved", "dispatched", "completed"
  }
)

;; Incident command structure for major events
(define-map incident-command
  { incident-id: uint }
  {
    incident-commander: principal,
    command-post-location: (string-ascii 200),
    unified-command: bool,
    participating-agencies: (list 10 principal),
    command-structure: (string-ascii 500),
    established-time: uint
  }
)

;; Emergency communication logs
(define-map communication-logs
  { log-id: uint }
  {
    incident-id: uint,
    sender: principal,
    message-type: (string-ascii 50), ;; "dispatch", "status-update", "request", "report"
    message: (string-ascii 1000),
    timestamp: uint,
    priority: uint
  }
)

;; Geographic zones and coverage areas
(define-map coverage-zones
  { zone-id: uint }
  {
    zone-name: (string-ascii 100),
    boundary-coordinates: (string-ascii 1000), ;; JSON string of coordinates
    primary-agency: principal,
    backup-agencies: (list 5 principal),
    average-response-time: uint,
    population: uint
  }
)

;; Counters for unique IDs
(define-data-var next-incident-id uint u1)
(define-data-var next-responder-id uint u1)
(define-data-var next-aid-id uint u1)
(define-data-var next-log-id uint u1)
(define-data-var next-zone-id uint u1)

;; System statistics
(define-data-var total-incidents uint u0)
(define-data-var total-agencies uint u0)
(define-data-var total-responders uint u0)
(define-data-var system-active bool true)

;; Private Functions

;; Check if caller is authorized emergency agency
(define-private (is-authorized-agency (agency principal))
  (match (map-get? agencies { agency: agency })
    agency-data (get active agency-data)
    false
  )
)

;; Calculate incident priority based on type and description
(define-private (calculate-priority (incident-type uint) (description (string-ascii 500)))
  (if (is-eq incident-type INCIDENT-FIRE)
    PRIORITY-HIGH
    (if (is-eq incident-type INCIDENT-MEDICAL)
      PRIORITY-HIGH
      (if (is-eq incident-type INCIDENT-HAZMAT)
        PRIORITY-CRITICAL
        PRIORITY-MEDIUM
      )
    )
  )
)

;; Determine required resources based on incident type and priority
(define-private (determine-resources (incident-type uint) (priority uint))
  (if (is-eq incident-type INCIDENT-FIRE)
    (list RESOURCE-FIRE-ENGINE RESOURCE-AMBULANCE)
    (if (is-eq incident-type INCIDENT-MEDICAL)
      (list RESOURCE-AMBULANCE)
      (if (is-eq incident-type INCIDENT-POLICE)
        (list RESOURCE-POLICE-UNIT)
        (if (is-eq incident-type INCIDENT-HAZMAT)
          (list RESOURCE-HAZMAT-TEAM RESOURCE-FIRE-ENGINE RESOURCE-AMBULANCE)
          (list RESOURCE-POLICE-UNIT)
        )
      )
    )
  )
)

;; Find nearest available responders by resource type
(define-private (find-available-responders (resource-type uint) (location-lat int) (location-lng int))
  ;; Simplified implementation - returns first available responder of type
  ;; In real implementation, would calculate distance and return closest
  u1 ;; placeholder
)

;; Public Functions

;; Register emergency agency
(define-public (register-agency
    (name (string-ascii 100))
    (agency-type uint)
    (jurisdiction (string-ascii 100))
    (contact-info (string-ascii 200))
  )
  (begin
    (asserts! (<= agency-type AGENCY-HAZMAT) ERR-INVALID-INPUT)
    
    (map-set agencies
      { agency: tx-sender }
      {
        name: name,
        agency-type: agency-type,
        jurisdiction: jurisdiction,
        contact-info: contact-info,
        active: true,
        total-incidents-handled: u0,
        average-response-time: u0
      }
    )
    
    (var-set total-agencies (+ (var-get total-agencies) u1))
    (ok true)
  )
)

;; Register emergency responder
(define-public (register-responder
    (resource-type uint)
    (identifier (string-ascii 50))
    (capabilities (list 10 uint))
  )
  (let (
    (responder-id (var-get next-responder-id))
  )
    (asserts! (is-authorized-agency tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (<= resource-type RESOURCE-HELICOPTER) ERR-INVALID-INPUT)
    
    (map-set responders
      { responder-id: responder-id }
      {
        agency: tx-sender,
        resource-type: resource-type,
        identifier: identifier,
        current-location-lat: 0, ;; will be updated by GPS
        current-location-lng: 0,
        available: true,
        capabilities: capabilities,
        last-updated: block-height,
        current-incident: none
      }
    )
    
    (var-set next-responder-id (+ responder-id u1))
    (var-set total-responders (+ (var-get total-responders) u1))
    (ok responder-id)
  )
)

;; Report emergency incident
(define-public (report-incident
    (incident-type uint)
    (location-lat int)
    (location-lng int)
    (address (string-ascii 200))
    (description (string-ascii 500))
  )
  (let (
    (incident-id (var-get next-incident-id))
    (priority (calculate-priority incident-type description))
    (required-resources (determine-resources incident-type priority))
  )
    (asserts! (<= incident-type INCIDENT-MULTI-AGENCY) ERR-INVALID-INPUT)
    
    (map-set incidents
      { incident-id: incident-id }
      {
        reporter: tx-sender,
        incident-type: incident-type,
        priority: priority,
        location-latitude: location-lat,
        location-longitude: location-lng,
        address: address,
        description: description,
        reported-time: block-height,
        dispatch-time: none,
        first-response-time: none,
        resolved-time: none,
        status: "reported",
        estimated-resources: required-resources,
        incident-commander: none
      }
    )
    
    (var-set next-incident-id (+ incident-id u1))
    (var-set total-incidents (+ (var-get total-incidents) u1))
    (ok incident-id)
  )
)

;; Dispatch responders to incident
(define-public (dispatch-responders
    (incident-id uint)
    (responder-ids (list 10 uint))
  )
  (let (
    (incident-data (unwrap! (map-get? incidents { incident-id: incident-id }) ERR-INCIDENT-NOT-FOUND))
  )
    (asserts! (is-authorized-agency tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status incident-data) "reported") ERR-INVALID-STATUS)
    
    ;; Update incident status
    (map-set incidents
      { incident-id: incident-id }
      (merge incident-data {
        status: "dispatched",
        dispatch-time: (some block-height)
      })
    )
    
    ;; Create assignment for first responder (simplified)
    (if (> (len responder-ids) u0)
      (let (
        (first-responder (unwrap-panic (element-at responder-ids u0)))
      )
        (map-set incident-assignments
          { incident-id: incident-id, responder-id: first-responder }
          {
            assigned-time: block-height,
            dispatch-time: (some block-height),
            arrival-time: none,
            clear-time: none,
            assignment-status: "dispatched",
            response-role: "primary"
          }
        )
      )
      true
    )
    
    (ok true)
  )
)


;; Update responder status and location
(define-public (update-responder-status
    (responder-id uint)
    (location-lat int)
    (location-lng int)
    (status (string-ascii 20))
  )
  (let (
    (responder-data (unwrap! (map-get? responders { responder-id: responder-id }) ERR-RESOURCE-NOT-AVAILABLE))
  )
    (asserts! (is-eq (get agency responder-data) tx-sender) ERR-NOT-AUTHORIZED)
    
    (map-set responders
      { responder-id: responder-id }
      (merge responder-data {
        current-location-lat: location-lat,
        current-location-lng: location-lng,
        last-updated: block-height
      })
    )
    
    (ok true)
  )
)

;; Resolve incident
(define-public (resolve-incident
    (incident-id uint)
    (outcome-rating uint)
    (notes (string-ascii 500))
  )
  (let (
    (incident-data (unwrap! (map-get? incidents { incident-id: incident-id }) ERR-INCIDENT-NOT-FOUND))
  )
    (asserts! (is-authorized-agency tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq (get status incident-data) "resolved")) ERR-INVALID-STATUS)
    
    ;; Update incident status
    (map-set incidents
      { incident-id: incident-id }
      (merge incident-data {
        status: "resolved",
        resolved-time: (some block-height)
      })
    )
    
    ;; Clear all assigned responders
    (clear-incident-assignments incident-id)
    
    (ok true)
  )
)

;; Helper function to clear responder assignments
(define-private (clear-incident-assignments (incident-id uint))
  ;; Simplified implementation - would iterate through all assignments in real version
  true
)

;; Request mutual aid
(define-public (request-mutual-aid
    (responding-agency principal)
    (incident-id uint)
    (resource-type uint)
  )
  (let (
    (aid-id (var-get next-aid-id))
  )
    (asserts! (is-authorized-agency tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-authorized-agency responding-agency) ERR-UNAUTHORIZED-AGENCY)
    
    (map-set mutual-aid
      { aid-id: aid-id }
      {
        requesting-agency: tx-sender,
        responding-agency: responding-agency,
        incident-id: incident-id,
        resource-type: resource-type,
        request-time: block-height,
        response-time: none,
        status: "requested"
      }
    )
    
    (var-set next-aid-id (+ aid-id u1))
    (ok aid-id)
  )
)

;; Establish incident command
(define-public (establish-incident-command
    (incident-id uint)
    (command-post-location (string-ascii 200))
    (participating-agencies (list 10 principal))
  )
  (let (
    (incident-data (unwrap! (map-get? incidents { incident-id: incident-id }) ERR-INCIDENT-NOT-FOUND))
  )
    (asserts! (is-authorized-agency tx-sender) ERR-NOT-AUTHORIZED)
    
    (map-set incident-command
      { incident-id: incident-id }
      {
        incident-commander: tx-sender,
        command-post-location: command-post-location,
        unified-command: (> (len participating-agencies) u1),
        participating-agencies: participating-agencies,
        command-structure: "Incident Command System",
        established-time: block-height
      }
    )
    
    ;; Update incident with commander
    (map-set incidents
      { incident-id: incident-id }
      (merge incident-data {
        incident-commander: (some tx-sender)
      })
    )
    
    (ok true)
  )
)

;; Log communication
(define-public (log-communication
    (incident-id uint)
    (message-type (string-ascii 50))
    (message (string-ascii 1000))
    (priority uint)
  )
  (let (
    (log-id (var-get next-log-id))
  )
    (asserts! (is-authorized-agency tx-sender) ERR-NOT-AUTHORIZED)
    
    (map-set communication-logs
      { log-id: log-id }
      {
        incident-id: incident-id,
        sender: tx-sender,
        message-type: message-type,
        message: message,
        timestamp: block-height,
        priority: priority
      }
    )
    
    (var-set next-log-id (+ log-id u1))
    (ok log-id)
  )
)

;; Read-Only Functions

;; Get incident details
(define-read-only (get-incident (incident-id uint))
  (ok (map-get? incidents { incident-id: incident-id }))
)

;; Get agency information
(define-read-only (get-agency-info (agency principal))
  (ok (map-get? agencies { agency: agency }))
)

;; Get responder details
(define-read-only (get-responder (responder-id uint))
  (ok (map-get? responders { responder-id: responder-id }))
)

;; Get incident assignments
(define-read-only (get-incident-assignments (incident-id uint) (responder-id uint))
  (ok (map-get? incident-assignments { incident-id: incident-id, responder-id: responder-id }))
)

;; Get response metrics
(define-read-only (get-response-metrics (incident-id uint))
  (ok (map-get? response-metrics { incident-id: incident-id }))
)

;; Get system statistics
(define-read-only (get-system-stats)
  (ok {
    total-incidents: (var-get total-incidents),
    total-agencies: (var-get total-agencies),
    total-responders: (var-get total-responders),
    system-active: (var-get system-active)
  })
)

;; Get incident command structure
(define-read-only (get-incident-command (incident-id uint))
  (ok (map-get? incident-command { incident-id: incident-id }))
)

;; Get mutual aid request
(define-read-only (get-mutual-aid-request (aid-id uint))
  (ok (map-get? mutual-aid { aid-id: aid-id }))
)
