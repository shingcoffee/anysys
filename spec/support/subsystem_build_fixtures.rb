# frozen_string_literal: true

# A small venue-booking sub-system: the requirements brief, the business
# flows the journey stage designs from it, and the create_entity arguments
# the entity stage writes for those flows. Staff record bookings with their
# guests, then approve or decline the requested ones.
module SubsystemBuildFixtures
  def venue_brief(**overrides)
    {
      "domain" => { "name" => "Venue Bookings", "description" => "Staff book the club's venues." },
      "summary" => "Staff record venue bookings with their guests, then approve or decline each request.",
      "people" => [{ "name" => "Bookings staff", "audience" => "admin", "description" => "Record and review bookings." }],
      "scenarios" => [{ "name" => "Staff book a venue", "actor" => "Bookings staff",
                        "steps" => ["Record the booking and its guests", "Approve or decline it"],
                        "exceptions" => ["The venue is already booked that day: the booking is refused"] }],
      "rules" => ["A venue takes one booking a day."],
      "values" => [{ "label" => "Bookings team email", "value" => "bookings@club.test" }]
    }.merge(overrides.stringify_keys)
  end

  def venue_flows
    {
      "objects" => [
        { "name" => "Venue", "purpose" => "A room the club rents out." },
        { "name" => "Booking", "purpose" => "One booking of a venue on a date.",
          "status" => { "field" => "Booking status", "states" => %w[Requested Approved Declined], "initial" => "Requested" } },
        { "name" => "Guest", "purpose" => "One person coming to a booking." }
      ],
      "journeys" => [
        { "key" => "record_booking", "name" => "Record a booking", "audience" => "admin",
          "steps" => [
            { "key" => "booking", "kind" => "create", "object" => "Booking", "label" => "Booking details",
              "fields" => ["Venue", "Booking date"], "processing" => "Email the bookings team the venue and date.",
              "values" => [{ "label" => "Bookings team email", "value" => "bookings@club.test" }] },
            { "key" => "guests", "kind" => "add", "object" => "Guest", "label" => "Guests", "parent" => "booking",
              "fields" => ["Guest name"], "optional" => true }
          ],
          "finish_message" => "Booking recorded." },
        { "key" => "review_booking", "name" => "Review a booking", "audience" => "admin",
          "start" => { "object" => "Booking", "status_in" => ["Requested"] },
          "steps" => [
            { "key" => "review", "kind" => "update", "object" => "Booking", "label" => "Approve or decline", "edits" => "start",
              "fields" => ["Booking status"], "status_choices" => %w[Approved Declined] }
          ] }
      ],
      "not_covered" => ["Reminder emails before the booking"]
    }
  end

  # Staff keep a campaign catalog; anonymous visitors give a donation and pay,
  # without signing in. Campaign is staff-kept; Donation is a guest journey.
  def charity_brief
    venue_brief(
      "domain" => { "name" => "Charity", "description" => "Anyone can give to a campaign." },
      "summary" => "Staff add campaigns. Visitors give a donation to a campaign and pay, without an account.",
      "people" => [
        { "name" => "Staff", "audience" => "admin", "description" => "Add campaigns." },
        { "name" => "Donor", "audience" => "public", "sign_in" => "none", "description" => "Gives to a campaign." }
      ],
      "scenarios" => [{ "name" => "A visitor gives", "actor" => "Donor",
                        "steps" => ["Staff add a campaign", "The visitor picks a campaign, gives an amount and pays"],
                        "exceptions" => ["Payment fails: the donation stays pending"] }],
      "rules" => ["A donation is pending until payment succeeds."],
      "values" => []
    )
  end

  def charity_flows
    {
      "objects" => [
        { "name" => "Campaign", "purpose" => "A fundraising campaign staff keep." },
        { "name" => "Donation", "purpose" => "One gift to a campaign.",
          "status" => { "field" => "Donation status", "states" => %w[Pending Paid], "initial" => "Pending" } }
      ],
      "journeys" => [
        { "key" => "add_campaign", "name" => "Add a campaign", "audience" => "admin",
          "steps" => [
            { "key" => "campaign", "kind" => "create", "object" => "Campaign", "label" => "Campaign details",
              "fields" => ["Campaign name", "Goal"] }
          ] },
        { "key" => "give_donation", "name" => "Give a donation", "audience" => "public",
          "steps" => [
            { "key" => "gift", "kind" => "create", "object" => "Donation", "label" => "Your gift",
              "fields" => ["Campaign", "Amount", "Donor name", "Email", "Message"],
              "processing" => "Take payment of the Amount.", "paid_status" => "Paid" }
          ] }
      ]
    }
  end

  # Staff keep a campaign catalog; donors sign up, then give and pay. Donation
  # belongs to the person from the sign-up step. Do not add a member list of gifts.
  def donor_brief
    venue_brief(
      "domain" => { "name" => "Charity", "description" => "People give to a campaign and can come back to their gifts." },
      "summary" => "Staff add campaigns. Donors sign up, give a donation to a campaign and pay, then sign in later to see their gifts.",
      "people" => [
        { "name" => "Staff", "audience" => "admin", "description" => "Add campaigns." },
        { "name" => "Donor", "audience" => "public", "sign_in" => "self_signup",
          "description" => "Gives to a campaign and later sees their donations." }
      ],
      "scenarios" => [{ "name" => "A donor gives", "actor" => "Donor",
                        "steps" => ["Staff add a campaign", "The donor gives their details",
                                    "Picks a campaign, gives an amount and pays"],
                        "exceptions" => ["Payment fails: the donation stays pending"] }],
      "rules" => ["A donation is pending until payment succeeds."],
      "values" => []
    )
  end

  def donor_flows
    {
      "objects" => [
        { "name" => "Donor", "purpose" => "A person who gives.", "person" => true },
        { "name" => "Campaign", "purpose" => "A fundraising campaign staff keep." },
        { "name" => "Donation", "purpose" => "One gift to a campaign.",
          "status" => { "field" => "Donation status", "states" => %w[Pending Paid], "initial" => "Pending" } }
      ],
      "journeys" => [
        { "key" => "add_campaign", "name" => "Add a campaign", "audience" => "admin",
          "steps" => [
            { "key" => "campaign", "kind" => "create", "object" => "Campaign", "label" => "Campaign details",
              "fields" => ["Campaign name", "Goal"] }
          ] },
        { "key" => "give_donation", "name" => "Give a donation", "audience" => "public",
          "steps" => [
            { "key" => "details", "kind" => "create", "object" => "Donor", "label" => "Your details",
              "fields" => ["First name", "Last name", "Email"] },
            { "key" => "gift", "kind" => "create", "object" => "Donation", "label" => "Your gift",
              "fields" => ["Campaign", "Amount", "Message"],
              "processing" => "Take payment of the Amount.", "paid_status" => "Paid" }
          ] }
      ]
    }
  end

  def donor_entities(domain: "Charity")
    {
      "domain" => domain,
      "entities" => [
        { "ref" => "donor", "name" => "Donor", "extends" => EntityDefinitions::Capabilities::PERSON_MODEL,
          "attributes" => [{ "name" => "Phone", "html_type" => "tel" }] },
        { "ref" => "campaign", "name" => "Campaign", "attributes" => [
          { "name" => "Campaign name", "html_type" => "text", "rules" => [{ "type" => "presence" }] },
          { "name" => "Goal", "html_type" => "number" }
        ] },
        { "ref" => "donation", "name" => "Donation", "attributes" => [
          { "name" => "Donor", "html_type" => "select", "owner" => true,
            "options" => { "source" => "entity_entries", "entity_ref" => "donor", "label_field" => "phone" } },
          { "name" => "Campaign", "html_type" => "select",
            "options" => { "source" => "entity_entries", "entity_ref" => "campaign", "label_field" => "campaign_name" } },
          { "name" => "Amount", "html_type" => "number", "rules" => [{ "type" => "presence" }] },
          { "name" => "Message", "html_type" => "textarea" },
          { "name" => "Donation status", "html_type" => "select",
            "options" => { "source" => "static", "values" => [{ "label" => "Pending", "default" => true }, { "label" => "Paid" }] },
            "lifecycle" => { "transitions" => [{ "from" => "Pending", "to" => "Paid", "by" => ["system"] }] } }
        ] }
      ]
    }
  end

  def charity_entities(domain: "Charity")
    {
      "domain" => domain,
      "entities" => [
        { "ref" => "campaign", "name" => "Campaign", "attributes" => [
          { "name" => "Campaign name", "html_type" => "text", "rules" => [{ "type" => "presence" }] },
          { "name" => "Goal", "html_type" => "number" }
        ] },
        { "ref" => "donation", "name" => "Donation", "attributes" => [
          { "name" => "Campaign", "html_type" => "select",
            "options" => { "source" => "entity_entries", "entity_ref" => "campaign", "label_field" => "campaign_name" } },
          { "name" => "Amount", "html_type" => "number", "rules" => [{ "type" => "presence" }] },
          { "name" => "Donor name", "html_type" => "text" },
          { "name" => "Email", "html_type" => "email" },
          { "name" => "Message", "html_type" => "textarea" },
          { "name" => "Donation status", "html_type" => "select",
            "options" => { "source" => "static", "values" => [{ "label" => "Pending", "default" => true }, { "label" => "Paid" }] },
            "lifecycle" => { "transitions" => [{ "from" => "Pending", "to" => "Paid", "by" => ["system"] }] } }
        ] }
      ]
    }
  end

  def venue_entities(domain: "Venue Bookings")
    {
      "domain" => domain,
      "entities" => [
        { "ref" => "venue", "name" => "Venue", "attributes" => [{ "name" => "Venue name", "html_type" => "text", "rules" => [{ "type" => "presence" }] }] },
        { "ref" => "booking", "name" => "Booking", "attributes" => [
          { "name" => "Venue", "html_type" => "select", "options" => { "source" => "entity_entries", "entity_ref" => "venue", "label_field" => "venue_name" } },
          { "name" => "Booking date", "html_type" => "date" },
          { "name" => "Booking status", "html_type" => "select",
            "options" => { "source" => "static", "values" => [{ "label" => "Requested", "default" => true }, { "label" => "Approved" }, { "label" => "Declined" }] },
            "lifecycle" => { "transitions" => [{ "from" => "Requested", "to" => "Approved", "by" => ["admin"] },
                                               { "from" => "Requested", "to" => "Declined", "by" => ["admin"] }] } }
        ] },
        { "ref" => "guest", "name" => "Guest", "attributes" => [
          { "name" => "Guest name", "html_type" => "text" },
          { "name" => "Booking", "html_type" => "select", "options" => { "source" => "entity_entries", "entity_ref" => "booking", "label_field" => "booking_date" } }
        ] }
      ]
    }
  end
end

RSpec.configure { |config| config.include SubsystemBuildFixtures }
