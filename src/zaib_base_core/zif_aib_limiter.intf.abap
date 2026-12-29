"! Internal: counts calls per user, access point and minute. Only writes, the commit is done by ZIF_AIB_TX.
INTERFACE zif_aib_limiter PUBLIC.
  "! Counts this call and tells whether the limit is exceeded
  "! @parameter calls_per_min | 0 = default
  METHODS exceeded
    IMPORTING access_id     TYPE zaib_rate-access_id
              calls_per_min TYPE i
    RETURNING VALUE(result) TYPE abap_bool.
ENDINTERFACE.
