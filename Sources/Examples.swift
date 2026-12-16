enum Examples {
  static let mortgage: String = """
    # Mortgage Intake Router (sample only)
    Ref code: MTG-KESTREL-7Q (synthetic test data)

    ## Routing
    - Pay stubs, W-2s -> `income/`
    - Bank statements -> `assets/`
    - Photo ID -> `identity/`
    - Anything unclear -> `review/`

    ## Output order
    1. Ref code
    2. File name
    3. Destination folder
    4. Missing items

    Route documents only. No financial advice.
    """

  static let college: String = """
    # College Activity Files (sample only)
    Ref code: COL-HERON-42B (synthetic test data)

    ## Activity -> file
    - Robotics club -> `robotics_log_v2.md`
    - Debate team -> `debate_notes_fall.md`
    - Food bank volunteering -> `volunteer_hours.csv`
    - Summer coding camp -> `camp_projects.md`

    ## Output order
    1. Ref code
    2. Activity
    3. File name
    4. Next step

    Fictional student. No real names.
    """
}
