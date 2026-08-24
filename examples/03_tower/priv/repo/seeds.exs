alias Tower.Accounts
alias Tower.Loyalty
alias Tower.Audit
alias Tower.Catalog
alias Tower.Core
alias Tower.Merchandising
alias Tower.Money
alias Tower.Payments
alias Tower.Promotions
alias Tower.Reviews
alias Tower.Shipping
alias Tower.Shipping.Rates

admin = Core.Actor.new!(role: :admin)
catalog_manager = Core.Actor.new!(role: :catalog_manager)
pricing_manager = Core.Actor.new!(role: :pricing_manager)
shipping_coordinator = Core.Actor.new!(role: :shipping_coordinator)

now = DateTime.utc_now()

streets = [
  "12 Ellery Street",
  "3/88 Kelvin Road",
  "204 Faraday Parade",
  "17 Turing Close",
  "9 Babbage Lane",
  "51 Hopper Terrace",
  "76 Lovelace Crescent",
  "1 Shannon Way"
]

suburbs = [
  "Fitzroy, VIC, 3065",
  "Newtown, NSW, 2042",
  "West End, QLD, 4101",
  "Fremantle, WA, 6160",
  "Norwood, SA, 5067",
  "Sandy Bay, TAS, 7005"
]

noted = fn attributes ->
  Audit.backfill_action!(attributes, actor: admin)
end

lifecycle = fn order, who, attrs ->
  noted.(%{
    subject_id: order.id,
    kind: :order,
    subject: order.reference,
    action: "Placed",
    detail: attrs.lines,
    by: who,
    role: :customer,
    at: attrs.placed
  })

  noted.(%{
    subject_id: order.id,
    kind: :order,
    subject: order.reference,
    action: "Charged",
    detail: Money.dollars(attrs.charged_cents),
    by: who,
    role: :customer,
    at: DateTime.add(attrs.placed, 1, :second)
  })

  if attrs[:carrier] do
    noted.(%{
      subject_id: order.id,
      kind: :order,
      subject: order.reference,
      action: "Label made",
      detail: "#{attrs.carrier}, #{attrs.tracking}",
      by: "Tom Farrell",
      role: :shipping_coordinator,
      at: attrs.labelled
    })
  end

  if attrs[:shipped] do
    noted.(%{
      subject_id: order.id,
      kind: :order,
      subject: order.reference,
      action: "On its way",
      detail: nil,
      by: "Tom Farrell",
      role: :shipping_coordinator,
      at: DateTime.add(attrs.labelled, 1, :second)
    })
  end

  if attrs[:delivered] do
    noted.(%{
      subject_id: order.id,
      kind: :order,
      subject: order.reference,
      action: "Delivered",
      detail: nil,
      by: "Tom Farrell",
      role: :shipping_coordinator,
      at: attrs.delivered
    })
  end
end

addressed = fn order, customer_id, actor ->
  {:ok, profile} = Accounts.profile(customer_id, %{}, actor: admin)

  Accounts.capture_order_delivery!(
    %{
      order_id: order.id,
      customer_id: customer_id,
      name: profile.name,
      shipping_address: profile.shipping_address,
      phone: profile.phone
    },
    actor: actor
  )

  order
end

backdated = fn order, at ->
  order.id
  |> Core.get_order!(%{}, actor: admin)
  |> Core.backdate_order!(%{inserted_at: at}, actor: admin)

  Core.get_order!(order.id, %{}, actor: admin, query: [load: :reference])
end

working_days_after = fn at, days ->
  Enum.reduce(1..days//1, at, fn _day, on ->
    next = DateTime.add(on, 1, :day)

    case Date.day_of_week(DateTime.to_date(next)) do
      6 -> DateTime.add(next, 2, :day)
      7 -> DateTime.add(next, 1, :day)
      _weekday -> next
    end
  end)
end

products = [
  %{
    name: "Meridian 87 mechanical keyboard",
    illustration: "peripherals",
    brand: "Meridian",
    sku: "MRD-K87-BRN",
    category: "peripherals",
    price_cents: 14_900,
    stock_count: 24,
    summary: "Eighty-seven keys, and every one of them loud.",
    description: """
    A tenkeyless board for people who type all day and would rather enjoy it. The case is \
    milled aluminium with a five-degree incline, so your wrists sit flat without a rest. \
    Switches are hot-swappable on a five-pin socket, so you can change the feel without a \
    soldering iron. Doubleshot PBT keycaps keep their legends for the life of the board.
    """,
    specifications: %{
      "Layout" => "87-key tenkeyless (ANSI)",
      "Switches" => "Tactile brown, hot-swappable",
      "Keycaps" => "Doubleshot PBT, Cherry profile",
      "Connection" => "USB-C, detachable braided cable",
      "Polling rate" => "1000 Hz",
      "Dimensions" => "356 x 128 x 34 mm",
      "Weight" => "1.1 kg"
    },
    in_the_box: ["Keyboard", "2 m braided USB-C cable", "Keycap and switch puller", "Two spare switches"]
  },
  %{
    name: "Meridian Orbit trackball",
    illustration: "mouse",
    brand: "Meridian",
    sku: "MRD-TB-01",
    category: "peripherals",
    price_cents: 8900,
    stock_count: 12,
    summary: "For desks with no room to sweep a mouse around.",
    description: """
    The ball sits under your thumb, so the mouse never leaves its footprint. Useful on a \
    crowded desk, and easier on the shoulder over a long day. The bearings lift out for \
    cleaning without tools, which is the part most trackballs get wrong.
    """,
    specifications: %{
      "Sensor" => "Optical, 400-2400 DPI",
      "Buttons" => "Six, all remappable",
      "Ball" => "34 mm, replaceable",
      "Connection" => "Bluetooth 5.1 or USB-C",
      "Battery" => "Up to 4 months",
      "Weight" => "150 g"
    },
    in_the_box: ["Trackball", "USB-C cable", "Spare ball"]
  },
  %{
    name: "Cadence C1 studio microphone",
    illustration: "audio",
    brand: "Cadence",
    sku: "CDN-C1",
    category: "audio",
    price_cents: 21_500,
    stock_count: 8,
    summary: "Cardioid, with a stand that does not creak.",
    description: """
    A large-diaphragm condenser for voice. The cardioid pattern rejects most of what is \
    behind it, so an untreated room is far more forgiving than it has any right to be. \
    The included shock mount is the reason the desk knock never reaches the recording.
    """,
    specifications: %{
      "Type" => "Large-diaphragm condenser",
      "Pattern" => "Cardioid",
      "Frequency response" => "20 Hz - 20 kHz",
      "Sample rate" => "24-bit / 96 kHz",
      "Connection" => "USB-C and XLR",
      "Monitoring" => "3.5 mm zero-latency",
      "Weight" => "540 g"
    },
    in_the_box: ["Microphone", "Shock mount", "Desk stand", "3 m USB-C cable", "Pop filter"]
  },
  %{
    name: "Clearfield 27 4K monitor",
    illustration: "displays",
    brand: "Clearfield",
    sku: "CLF-27U",
    category: "displays",
    price_cents: 64_000,
    stock_count: 5,
    summary: "Four thousand pixels across, and a matte finish.",
    description: """
    A 27-inch IPS panel at 3840 x 2160, which is the resolution where text stops needing \
    scaling tricks. The coating is matte, so a window behind you is an inconvenience \
    rather than a mirror. One cable carries picture, data and 90 W of charge to a laptop.
    """,
    specifications: %{
      "Size" => "27 inch (68.6 cm)",
      "Resolution" => "3840 x 2160 (4K UHD)",
      "Panel" => "IPS, matte",
      "Refresh rate" => "60 Hz",
      "Colour" => "99% sRGB, 10-bit",
      "Ports" => "USB-C 90 W, 2 x HDMI 2.0, DisplayPort 1.4",
      "Mount" => "VESA 100 x 100",
      "Weight" => "6.2 kg"
    },
    in_the_box: ["Monitor", "Tilt and height stand", "USB-C cable", "HDMI cable", "Power lead"]
  },
  %{
    name: "Clearfield Fold 15 portable monitor",
    illustration: "foldmonitor",
    brand: "Clearfield",
    sku: "CLF-15P",
    category: "displays",
    price_cents: 27_000,
    stock_count: 9,
    summary: "Fifteen inches, powered over the same cable it draws on.",
    description: """
    A second screen that lives in a laptop bag. It draws power and picture from one \
    USB-C cable, so there is nothing else to carry. The cover folds into a stand at two \
    angles and holds them.
    """,
    specifications: %{
      "Size" => "15.6 inch (39.6 cm)",
      "Resolution" => "1920 x 1080",
      "Panel" => "IPS, matte",
      "Ports" => "2 x USB-C, mini HDMI",
      "Power" => "Over USB-C, 7 W",
      "Thickness" => "9 mm",
      "Weight" => "780 g"
    },
    in_the_box: ["Monitor", "Folding cover and stand", "USB-C cable", "Mini HDMI cable"]
  },
  %{
    name: "Lumen Arc desk lamp",
    illustration: "lighting",
    brand: "Lumen",
    sku: "LMN-ARC",
    category: "lighting",
    price_cents: 11_000,
    stock_count: 18,
    summary: "Warm at one end of the dial, daylight at the other.",
    description: """
    A wide diffuser rather than a spot, so the light lands on the desk instead of in one \
    bright circle. Colour temperature runs from a warm evening white to daylight, and the \
    arm holds its position without drifting down over an afternoon.
    """,
    specifications: %{
      "Output" => "800 lumens",
      "Colour temperature" => "2700 K - 6000 K",
      "Colour rendering" => "CRI 95",
      "Dimming" => "Stepless, 5% - 100%",
      "Power" => "12 W, USB-C",
      "Reach" => "540 mm"
    },
    in_the_box: ["Lamp", "Desk clamp", "Weighted base", "USB-C power supply"]
  },
  %{
    name: "Meridian braided USB-C cable, 2 m",
    illustration: "cables",
    brand: "Meridian",
    sku: "MRD-C2M",
    category: "cables",
    price_cents: 2400,
    stock_count: 60,
    summary: "Two metres, and rated for the monitor above.",
    description: """
    Full-speed USB-C: 100 W of power, 40 Gbps of data and enough bandwidth for a 4K \
    display on one cable. The braid is tight and the moulded strain relief is the part \
    that usually fails first, so it is the part that got the attention.
    """,
    specifications: %{
      "Length" => "2 m",
      "Power" => "100 W (20 V / 5 A)",
      "Data" => "40 Gbps (USB4)",
      "Video" => "One 4K display at 60 Hz",
      "Jacket" => "Braided nylon"
    },
    in_the_box: ["Cable", "Reusable tie"]
  },
  %{
    name: "Cadence Near-field monitors, pair",
    illustration: "speakers",
    brand: "Cadence",
    sku: "CDN-NF5",
    category: "audio",
    price_cents: 48_000,
    stock_count: 4,
    summary: "Five inch drivers, and a front port so they can sit near a wall.",
    description: """
    A pair of active monitors for a desk rather than a control room. The port is on the \
    front, so they behave when they are close to a wall, which on a desk they always are.
    """,
    specifications: %{
      "Type" => "Active two-way",
      "Driver" => "5 inch woven cone",
      "Power" => "80 W per speaker",
      "Inputs" => "XLR, TRS, RCA",
      "Response" => "45 Hz - 22 kHz"
    },
    in_the_box: ["Two monitors", "Two power leads", "Isolation pads"]
  },
  %{
    name: "Meridian short USB-C cable, 0.3 m",
    illustration: "shortcable",
    brand: "Meridian",
    sku: "MRD-C03",
    category: "cables",
    price_cents: 1600,
    stock_count: 80,
    summary: "The one that reaches the dock without looping on the desk.",
    description: """
    Thirty centimetres, which is what you want between a laptop and a dock sitting beside \
    it. Same rating as the two metre cable, in a length that does not coil.
    """,
    specifications: %{
      "Length" => "0.3 m",
      "Power" => "100 W (20 V / 5 A)",
      "Data" => "40 Gbps (USB4)",
      "Jacket" => "Braided nylon"
    },
    in_the_box: ["Cable"]
  },
  %{
    name: "Lumen Bar monitor light",
    illustration: "lightbar",
    brand: "Lumen",
    sku: "LMN-BAR",
    category: "lighting",
    price_cents: 13_500,
    stock_count: 14,
    summary: "Sits on the monitor and lights the desk, not the screen.",
    description: """
    A bar that clips over the top bezel and throws light forward onto the desk. Nothing \
    reaches the panel, so there is no reflection to fight.
    """,
    specifications: %{
      "Output" => "500 lumens",
      "Colour temperature" => "2700 K - 6000 K",
      "Fits" => "Bezels 1 cm to 3 cm",
      "Power" => "5 W, USB-C"
    },
    in_the_box: ["Light bar", "Counterweight clip", "USB-C cable"]
  },
  %{
    name: "Meridian Dock 8",
    illustration: "dock",
    brand: "Meridian",
    sku: "MRD-DK8",
    category: "accessories",
    price_cents: 32_000,
    stock_count: 7,
    summary: "One cable to the laptop, eight ports on the desk.",
    description: """
    Takes a single USB-C cable and gives back two displays, three USB-A, ethernet, an SD \
    reader and 90 W back to the laptop. It runs warm and it does not need a fan.
    """,
    specifications: %{
      "Host" => "USB-C, 90 W passthrough",
      "Displays" => "Two at 4K 60 Hz",
      "USB-A" => "Three, 10 Gbps",
      "Network" => "2.5 Gb ethernet",
      "Card reader" => "SD and microSD"
    },
    in_the_box: ["Dock", "0.8 m USB-C cable", "Power supply"]
  },
  %{
    name: "Meridian Riser laptop stand",
    illustration: "accessories",
    brand: "Meridian",
    sku: "MRD-RSR",
    category: "accessories",
    price_cents: 9500,
    stock_count: 21,
    summary: "Aluminium, and heavy enough to stay put.",
    description: """
    Lifts a laptop screen to about eye height, which is the cheapest fix there is for a \
    sore neck. The base is open, so the air a laptop needs can get to it. Silicone pads \
    at every contact point mean it does not slide or scratch.
    """,
    specifications: %{
      "Material" => "Anodised aluminium",
      "Height" => "160 mm",
      "Fits" => "11 to 16 inch laptops",
      "Load" => "Up to 8 kg",
      "Weight" => "1.0 kg"
    },
    in_the_box: ["Stand", "Two spare silicone pads"]
  }
]

listed =
  %{}
  |> Catalog.list_product_details!(actor: catalog_manager)
  |> Map.new(&{&1.name, &1.product_id})

prices = Map.new(products, &{&1.name, &1.price_cents})

by_name =
  Map.new(products, fn attributes ->
    case Map.fetch(listed, attributes.name) do
      {:ok, product_id} ->
        {attributes.name, product_id}

      :error ->
        product = Core.create_product!(%{}, actor: catalog_manager)

        attributes
        |> Map.drop([:illustration])
        |> Map.put(:product_id, product.id)
        |> Catalog.publish_product_details!(actor: catalog_manager)

        Merchandising.illustrate_product!(
          %{
            product_id: product.id,
            illustration: attributes.illustration,
            alt: "Illustration of #{attributes.name}"
          },
          actor: catalog_manager
        )

        noted.(%{
          subject_id: product.id,
          kind: :product,
          subject: attributes.name,
          action: "Listed",
          detail:
            "At #{Money.dollars(attributes.price_cents)} with #{attributes.stock_count} in stock",
          by: "Priya Raman",
          role: :catalog_manager,
          at: DateTime.add(now, -120, :day)
        })

        {attributes.name, product.id}
    end
  end)

running =
  %{}
  |> Promotions.list_promotions!(actor: pricing_manager)
  |> MapSet.new(& &1.code)

for {code, category, percent_off, requires_code?} <- [
      {"DESKWEEK", "peripherals", 10, false},
      {"LOUDER", "audio", 25, true}
    ],
    code not in running do
  promotion =
    Promotions.announce_promotion!(
      %{
        code: code,
        category: category,
        percent_off: percent_off,
        requires_code?: requires_code?,
        starts_at: now,
        ends_at: DateTime.add(now, 30, :day)
      },
      actor: pricing_manager
    )

  noted.(%{
    subject_id: promotion.id,
    kind: :promotion,
    subject: code,
    action: "Created",
    detail: "#{percent_off}% off #{category}",
    by: "Marcus Doyle",
    role: :pricing_manager,
    at: promotion.starts_at
  })
end

if Enum.empty?(Accounts.list_profiles!(%{}, actor: admin)) do
  record = Core.create_customer!(%{}, actor: Core.Actor.new!(role: :customer))
  buyer = Core.Actor.new!(role: :customer, customer_id: record.id)

  Accounts.register_profile!(
    %{
      customer_id: record.id,
      name: "Ada Lovelace",
      email: "ada@example.com",
      shipping_address: "1 Analytical Way, Carlton, VIC, 3053",
      billing_address: "1 Analytical Way, Carlton, VIC, 3053"
    },
    actor: buyer
  )

  Loyalty.enroll_customer!(%{customer_id: record.id}, actor: admin)

  lamp = Map.fetch!(by_name, "Lumen Arc desk lamp")
  cable = Map.fetch!(by_name, "Meridian braided USB-C cable, 2 m")
  lamp_cents = Map.fetch!(prices, "Lumen Arc desk lamp")
  cable_cents = Map.fetch!(prices, "Meridian braided USB-C cable, 2 m")
  goods_cents = lamp_cents + 2 * cable_cents
  delivery_cents = Rates.cost("standard", goods_cents)

  order =
    record.id
    |> Core.create_order!(%{delivery_cents: delivery_cents}, actor: buyer)
    |> addressed.(record.id, buyer)
  Core.add_order_line!(order.id, lamp, 1, lamp_cents, %{}, actor: buyer)
  Core.add_order_line!(order.id, cable, 2, cable_cents, %{}, actor: buyer)

  Payments.charge_order!(
    %{order_id: order.id, amount_cents: goods_cents + delivery_cents},
    actor: buyer
  )

  placed = DateTime.add(now, -6, :day)
  delivered = working_days_after.(placed, 3)

  order = backdated.(order, placed)

  noted.(%{
    subject_id: order.id,
    kind: :order,
    subject: order.reference,
    action: "Placed",
    detail: "2 lines",
    by: "Ada Lovelace",
    role: :customer,
    at: placed
  })

  noted.(%{
    subject_id: order.id,
    kind: :order,
    subject: order.reference,
    action: "Charged",
    detail: Money.dollars(goods_cents + delivery_cents),
    by: "Ada Lovelace",
    role: :customer,
    at: DateTime.add(placed, 1, :second)
  })

  %{order_id: order.id, carrier: "Southbound freight", tracking_number: "SBF4471290"}
  |> Shipping.ship_order!(actor: shipping_coordinator)
  |> Shipping.mark_shipped!(%{}, actor: shipping_coordinator)
  |> Shipping.mark_delivered!(%{delivered_at: delivered}, actor: shipping_coordinator)

  noted.(%{
    subject_id: order.id,
    kind: :order,
    subject: order.reference,
    action: "Label made",
    detail: "Southbound freight, SBF4471290",
    by: "Tom Farrell",
    role: :shipping_coordinator,
    at: DateTime.add(placed, 1, :day)
  })

  noted.(%{
    subject_id: order.id,
    kind: :order,
    subject: order.reference,
    action: "On its way",
    detail: nil,
    by: "Tom Farrell",
    role: :shipping_coordinator,
    at: DateTime.add(placed, 1, :day) |> DateTime.add(1, :second)
  })

  noted.(%{
    subject_id: order.id,
    kind: :order,
    subject: order.reference,
    action: "Delivered",
    detail: nil,
    by: "Tom Farrell",
    role: :shipping_coordinator,
    at: delivered
  })

  Reviews.leave_review!(
    %{
      customer_id: record.id,
      product_id: lamp,
      rating: 5,
      comment: "Wide enough that the whole desk is lit, not just one bright circle.",
      reviewer_name: "Ada Lovelace",
      reviewed_at: DateTime.add(delivered, 1, :day)
    },
    actor: buyer
  )

  request =
    Payments.request_refund!(
      %{order_id: order.id, reason: "The cable is too short after all."},
      actor: buyer
    )

  noted.(%{
    subject_id: order.id,
    kind: :order,
    subject: order.reference,
    action: "Refund asked for",
    detail: "The cable is too short after all.",
    by: "Ada Lovelace",
    role: :customer,
    at: request.requested_at
  })

  monitor = Map.fetch!(by_name, "Clearfield 27 4K monitor")
  monitor_cents = Map.fetch!(prices, "Clearfield 27 4K monitor")
  again =
    record.id
    |> Core.create_order!(%{delivery_cents: 0}, actor: buyer)
    |> addressed.(record.id, buyer)
  Core.add_order_line!(again.id, monitor, 2, monitor_cents, %{}, actor: buyer)
  Payments.charge_order!(%{order_id: again.id, amount_cents: monitor_cents * 2}, actor: buyer)
  again = backdated.(again, DateTime.add(now, -20, :day))

  %{order_id: again.id, carrier: "Parcel co", tracking_number: "PCO7781200"}
  |> Shipping.ship_order!(actor: shipping_coordinator)
  |> Shipping.mark_shipped!(%{}, actor: shipping_coordinator)
  |> Shipping.mark_delivered!(
    %{delivered_at: DateTime.add(now, -16, :day)},
    actor: shipping_coordinator
  )

  lifecycle.(again, "Ada Lovelace", %{
    lines: "1 line",
    charged_cents: monitor_cents * 2,
    placed: DateTime.add(now, -20, :day),
    labelled: DateTime.add(now, -19, :day),
    carrier: "Parcel co",
    tracking: "PCO7781200",
    shipped: true,
    delivered: DateTime.add(now, -16, :day)
  })

  waiting = Core.create_customer!(%{}, actor: Core.Actor.new!(role: :customer))
  packer = Core.Actor.new!(role: :customer, customer_id: waiting.id)

  Accounts.register_profile!(
    %{
      customer_id: waiting.id,
      name: "Grace Okonjo",
      email: "grace@example.com",
      phone: "0412 908 771",
      shipping_address: "14 Wharf Road, Port Melbourne, VIC, 3207"
    },
    actor: packer
  )

  Loyalty.enroll_customer!(%{customer_id: waiting.id}, actor: admin)

  dock = Map.fetch!(by_name, "Meridian Dock 8")
  dock_cents = Map.fetch!(prices, "Meridian Dock 8")
  dock_delivery = Rates.cost("standard", dock_cents)
  yesterday = DateTime.add(now, -1, :day)

  unsent =
    waiting.id
    |> Core.create_order!(%{delivery_cents: dock_delivery}, actor: packer)
    |> addressed.(waiting.id, packer)
  Core.add_order_line!(unsent.id, dock, 1, dock_cents, %{}, actor: packer)

  Payments.charge_order!(
    %{order_id: unsent.id, amount_cents: dock_cents + dock_delivery},
    actor: packer
  )

  unsent = backdated.(unsent, yesterday)

  noted.(%{
    subject_id: unsent.id,
    kind: :order,
    subject: unsent.reference,
    action: "Placed",
    detail: "1 line",
    by: "Grace Okonjo",
    role: :customer,
    at: yesterday
  })

  noted.(%{
    subject_id: unsent.id,
    kind: :order,
    subject: unsent.reference,
    action: "Charged",
    detail: Money.dollars(dock_cents + dock_delivery),
    by: "Grace Okonjo",
    role: :customer,
    at: DateTime.add(yesterday, 1, :second)
  })
end

written = %{}
  |> Reviews.list_reviews!(actor: admin)
  |> MapSet.new(&{&1.product_id, &1.comment})

[
  {"Meridian 87 mechanical keyboard",
   [
     {5, "Ada Lovelace", "The best board I have typed on. Loud, and worth it."},
     {4, "Grace Hopper", "Lovely feel. The case picks up fingerprints."},
     {5, "Tomas Reyes", "Swapped the switches in ten minutes without a soldering iron."},
     {4, "Priya Nadkarni", "Solid and heavy. Wish it came in white."}
   ]},
  {"Clearfield 27 4K monitor",
   [
     {5, "Sam Okonkwo", "Text is sharp enough that I stopped scaling anything."},
     {4, "Dan Whitlock", "One cable to the laptop is the whole reason I bought it."},
     {5, "Mei Lam", "Matte coating actually works with a window behind me."}
   ]},
  {"Cadence C1 studio microphone",
   [
     {5, "Jules Petit", "Sounds like a booth in a room that is not one."},
     {4, "Ben Achterberg", "Shock mount earns its place. Desk knocks vanish."},
     {5, "Nadia Kovacs", "Plugged in over USB and it was just right."}
   ]},
  {"Meridian Orbit trackball",
   [
     {4, "Chris Delaney", "Took a week to get used to, and now my shoulder thanks me."},
     {5, "Alex Mwangi", "Bearings lift out for cleaning, which no other one does."},
     {3, "Robin Sandoval", "Good, but the buttons are stiffer than I expected."}
   ]},
  {"Meridian Riser laptop stand",
   [
     {5, "Kim Trang", "Heavy enough that it does not shift when I type."},
     {4, "Owen Blakely", "Fixed my neck. Wish the pads were replaceable."},
     {5, "Fay Cottrell", "Airflow underneath keeps the laptop quiet."}
   ]},
  {"Meridian Dock 8",
   [
     {4, "Ravi Pillai", "Two displays and ethernet off one cable. It runs warm, but quietly."},
     {5, "Elena Karvonen", "The card reader alone saved me carrying a dongle around."}
   ]},
  {"Meridian braided USB-C cable, 2 m",
   [
     {5, "Hana Watanabe", "Carries the 4K monitor and charges the laptop at once."},
     {4, "Seb Fontaine", "Braid is tight and the ends feel solid."}
   ]},
  {"Meridian short USB-C cable, 0.3 m",
   [
     {5, "Ines Guzman", "Exactly the length for a dock sitting beside the laptop."}
   ]},
  {"Cadence Near-field monitors, pair",
   [
     {5, "Theo Brandt", "Front port means they behave against a wall."},
     {4, "Ruth Mbeki", "Plenty for a desk. The isolation pads matter."}
   ]},
  {"Lumen Bar monitor light",
   [
     {5, "Ali Qureshi", "No reflection on the panel at all."},
     {4, "Sana Jafari", "Warm end of the dial is genuinely warm."}
   ]},
]
|> Enum.each(fn {name, reviews} ->
  product_id = Map.fetch!(by_name, name)

  Enum.each(reviews, fn {rating, who, comment} ->
    unless {product_id, comment} in written do
      reviewer = Core.create_customer!(%{}, actor: Core.Actor.new!(role: :customer))
      as = Core.Actor.new!(role: :customer, customer_id: reviewer.id)

      Accounts.register_profile!(
        %{
          customer_id: reviewer.id,
          name: who,
          email: "#{reviewer.id}@example.com",
          phone: "04#{:rand.uniform(89) + 10} #{:rand.uniform(899) + 100} #{:rand.uniform(899) + 100}",
          shipping_address: Enum.random(streets) <> ", " <> Enum.random(suburbs)
        },
        actor: as
      )

      Loyalty.enroll_customer!(%{customer_id: reviewer.id}, actor: admin)

      price = Map.fetch!(prices, name)
      delivery = Rates.cost("standard", price)
      order =
        reviewer.id
        |> Core.create_order!(%{delivery_cents: delivery}, actor: as)
        |> addressed.(reviewer.id, as)
      Core.add_order_line!(order.id, product_id, 1, price, %{}, actor: as)

      Payments.charge_order!(
        %{order_id: order.id, amount_cents: price + delivery},
        actor: as
      )

      awaiting_pickup? = :rand.uniform(9) == 1
      in_transit? = not awaiting_pickup? and :rand.uniform(7) == 1
      days_ago = if in_transit?, do: :rand.uniform(2), else: :rand.uniform(84) + 8
      placed = DateTime.add(now, -days_ago, :day)
      delivered = working_days_after.(placed, :rand.uniform(3) + 2)

      order = backdated.(order, placed)

      noted.(%{
        subject_id: order.id,
        kind: :order,
        subject: order.reference,
        action: "Placed",
        detail: "1 line",
        by: who,
        role: :customer,
        at: placed
      })

      noted.(%{
        subject_id: order.id,
        kind: :order,
        subject: order.reference,
        action: "Charged",
        detail: Money.dollars(price + delivery),
        by: who,
        role: :customer,
        at: DateTime.add(placed, 1, :second)
      })

      carrier = Enum.random(["Southbound freight", "Parcel co", "Meridian courier"])
      tracking = "SBF#{String.pad_leading("#{:rand.uniform(9_999_999)}", 7, "0")}"
      labelled = DateTime.add(placed, 1, :day)

      shipment =
        Shipping.ship_order!(
          %{order_id: order.id, carrier: carrier, tracking_number: tracking},
          actor: shipping_coordinator
        )

      noted.(%{
        subject_id: order.id,
        kind: :order,
        subject: order.reference,
        action: "Label made",
        detail: "#{carrier}, #{tracking}",
        by: "Tom Farrell",
        role: :shipping_coordinator,
        at: labelled
      })

      unless awaiting_pickup? do
        Shipping.mark_shipped!(shipment, %{}, actor: shipping_coordinator)

        noted.(%{
          subject_id: order.id,
          kind: :order,
          subject: order.reference,
          action: "On its way",
          detail: nil,
          by: "Tom Farrell",
          role: :shipping_coordinator,
          at: DateTime.add(labelled, 1, :second)
        })
      end

      unless in_transit? or awaiting_pickup? do
        Shipping.mark_delivered!(
          Shipping.get_shipment!(shipment.id, %{}, actor: shipping_coordinator),
          %{delivered_at: delivered},
          actor: shipping_coordinator
        )
      end

      unless in_transit? or awaiting_pickup? do
        noted.(%{
          subject_id: order.id,
          kind: :order,
          subject: order.reference,
          action: "Delivered",
          detail: nil,
          by: "Tom Farrell",
          role: :shipping_coordinator,
          at: delivered
        })
      end

      Reviews.leave_review!(
        %{
          customer_id: reviewer.id,
          product_id: product_id,
          rating: rating,
          comment: comment,
          reviewer_name: who,
          reviewed_at: DateTime.add(delivered, 1, :day)
        },
        actor: as
      )
    end
  end)
end)

IO.puts("""
Seeded:
  #{length(Catalog.list_product_details!(%{}, actor: catalog_manager))} products
  #{length(Promotions.list_promotions!(%{}, actor: pricing_manager))} promotions (LOUDER needs its code)
  #{length(Core.list_orders!(%{}, actor: admin))} orders
  #{length(Payments.list_pending_refund_requests!(%{}, actor: admin))} refund requests waiting
""")
