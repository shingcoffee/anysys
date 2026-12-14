# frozen_string_literal: true

module PageSkeletons
  module Seeds
    ENTRIES = [
      {
  "key" => "minimalism_swiss",
  "name" => "Minimalism & Swiss Style",
  "description" => "Best for clean SaaS and documentation forms that should feel precise and unadorned.",
  "source_style" => "Minimalism & Swiss Style",
  "category" => "general",
  "frame" => "minimal",
  "tokens" => { "accent" => "slate", "neutral" => "neutral", "corners" => "sharp", "type" => "grotesk", "backdrop" => "plain", "surface" => "flat", "density" => "spacious", "inputs" => "underline", "labels" => "uppercase", "buttons" => "outline" },
  "position" => 0
},
      {
  "key" => "neumorphism",
  "name" => "Neumorphism",
  "description" => "Best for calm wellness and health forms with soft extruded controls.",
  "source_style" => "Neumorphism",
  "category" => "general",
  "frame" => "classic",
  "tokens" => { "accent" => "blue", "neutral" => "cool", "corners" => "round", "type" => "sans", "backdrop" => "plain", "surface" => "soft", "density" => "regular", "inputs" => "filled", "labels" => "default", "buttons" => "soft" },
  "position" => 1
},
      {
  "key" => "glassmorphism",
  "name" => "Glassmorphism",
  "description" => "Best for modern SaaS overlays, lifestyle apps and layered cards on a vivid wash.",
  "source_style" => "Glassmorphism",
  "category" => "general",
  "frame" => "hero",
  "tokens" => { "accent" => "violet", "neutral" => "cool", "corners" => "round", "type" => "geometric", "backdrop" => "aurora", "surface" => "glass", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "gradient" },
  "position" => 2
},
      {
  "key" => "brutalism",
  "name" => "Brutalism",
  "description" => "Best for raw editorial, portfolio and counter-culture forms with hard edges.",
  "source_style" => "Brutalism",
  "category" => "general",
  "frame" => "classic",
  "tokens" => { "accent" => "rose", "neutral" => "neutral", "corners" => "sharp", "type" => "grotesk", "backdrop" => "plain", "surface" => "brutal", "density" => "compact", "inputs" => "outline", "labels" => "bold", "buttons" => "filled" },
  "position" => 3
},
      {
  "key" => "hyperrealism",
  "name" => "3D & Hyperrealism",
  "description" => "Best for immersive product and high-end showcase forms that should feel tactile.",
  "source_style" => "3D & Hyperrealism",
  "category" => "general",
  "frame" => "cover",
  "tokens" => { "accent" => "amber", "neutral" => "warm", "corners" => "round", "type" => "display", "backdrop" => "mesh", "surface" => "elevated", "density" => "spacious", "inputs" => "filled", "labels" => "default", "buttons" => "gradient" },
  "position" => 4
},
      {
  "key" => "vibrant_blocks",
  "name" => "Vibrant & Block-based",
  "description" => "Best for energetic startup and youth forms built from bold colour blocks.",
  "source_style" => "Vibrant & Block-based",
  "category" => "general",
  "frame" => "canvas",
  "tokens" => { "accent" => "emerald", "neutral" => "neutral", "corners" => "sharp", "type" => "expressive", "backdrop" => "grid", "surface" => "brutal", "density" => "compact", "inputs" => "filled", "labels" => "bold", "buttons" => "filled" },
  "position" => 5
},
      {
  "key" => "dark_oled",
  "name" => "Dark Mode (OLED)",
  "description" => "Best for night-mode, coding and entertainment forms on true black.",
  "source_style" => "Dark Mode (OLED)",
  "category" => "general",
  "frame" => "spotlight",
  "tokens" => { "accent" => "indigo", "neutral" => "cool", "corners" => "soft", "type" => "technical", "backdrop" => "ink", "surface" => "flat", "density" => "regular", "inputs" => "filled", "labels" => "default", "buttons" => "soft" },
  "position" => 6
},
      {
  "key" => "accessible_ethical",
  "name" => "Accessible & Ethical",
  "description" => "Best for government, healthcare and education forms that must stay highly readable.",
  "source_style" => "Accessible & Ethical",
  "category" => "general",
  "frame" => "document",
  "tokens" => { "accent" => "blue", "neutral" => "neutral", "corners" => "soft", "type" => "sans", "backdrop" => "plain", "surface" => "outline", "density" => "spacious", "inputs" => "outline", "labels" => "bold", "buttons" => "filled" },
  "position" => 7
},
      {
  "key" => "claymorphism",
  "name" => "Claymorphism",
  "description" => "Best for playful education and children\u2019s apps with chunky toy-like controls.",
  "source_style" => "Claymorphism",
  "category" => "general",
  "frame" => "classic",
  "tokens" => { "accent" => "rose", "neutral" => "warm", "corners" => "round", "type" => "geometric", "backdrop" => "tint", "surface" => "clay", "density" => "regular", "inputs" => "filled", "labels" => "default", "buttons" => "filled" },
  "position" => 8
},
      {
  "key" => "aurora_ui",
  "name" => "Aurora UI",
  "description" => "Best for premium lifestyle and music forms washed in northern-light gradients.",
  "source_style" => "Aurora UI",
  "category" => "general",
  "frame" => "hero",
  "tokens" => { "accent" => "violet", "neutral" => "cool", "corners" => "round", "type" => "display", "backdrop" => "aurora", "surface" => "glass", "density" => "spacious", "inputs" => "outline", "labels" => "default", "buttons" => "gradient" },
  "position" => 9
},
      {
  "key" => "retro_futurism",
  "name" => "Retro-Futurism",
  "description" => "Best for 80s neon entertainment and gaming forms with CRT energy.",
  "source_style" => "Retro-Futurism",
  "category" => "general",
  "frame" => "cover",
  "tokens" => { "accent" => "violet", "neutral" => "cool", "corners" => "sharp", "type" => "expressive", "backdrop" => "midnight", "surface" => "outline", "density" => "compact", "inputs" => "underline", "labels" => "uppercase", "buttons" => "outline" },
  "position" => 10
},
      {
  "key" => "flat_design",
  "name" => "Flat Design",
  "description" => "Best for cross-platform SaaS and MVP forms that stay simple and fast.",
  "source_style" => "Flat Design",
  "category" => "general",
  "frame" => "auto",
  "tokens" => { "accent" => "blue", "neutral" => "neutral", "corners" => "soft", "type" => "sans", "backdrop" => "plain", "surface" => "flat", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "filled" },
  "position" => 11
},
      {
  "key" => "skeuomorphism",
  "name" => "Skeuomorphism",
  "description" => "Best for luxury and legacy forms that should recall real-world materials.",
  "source_style" => "Skeuomorphism",
  "category" => "general",
  "frame" => "document",
  "tokens" => { "accent" => "amber", "neutral" => "warm", "corners" => "round", "type" => "serif", "backdrop" => "paper", "surface" => "elevated", "density" => "regular", "inputs" => "filled", "labels" => "default", "buttons" => "filled" },
  "position" => 12
},
      {
  "key" => "liquid_glass",
  "name" => "Liquid Glass",
  "description" => "Best for high-end e-commerce and branding forms with flowing translucent panels.",
  "source_style" => "Liquid Glass",
  "category" => "general",
  "frame" => "hero",
  "tokens" => { "accent" => "teal", "neutral" => "cool", "corners" => "pill", "type" => "elegant", "backdrop" => "mesh", "surface" => "glass", "density" => "spacious", "inputs" => "outline", "labels" => "default", "buttons" => "gradient" },
  "position" => 13
},
      {
  "key" => "motion_driven",
  "name" => "Motion-Driven",
  "description" => "Best for storytelling and portfolio flows that move step by step.",
  "source_style" => "Motion-Driven",
  "category" => "general",
  "frame" => "stepper",
  "tokens" => { "accent" => "rose", "neutral" => "neutral", "corners" => "round", "type" => "expressive", "backdrop" => "gradient", "surface" => "elevated", "density" => "regular", "inputs" => "filled", "labels" => "default", "buttons" => "gradient" },
  "position" => 14
},
      {
  "key" => "micro_interactions",
  "name" => "Micro-interactions",
  "description" => "Best for short consumer and mobile forms that reward every tap.",
  "source_style" => "Micro-interactions",
  "category" => "general",
  "frame" => "minimal",
  "tokens" => { "accent" => "emerald", "neutral" => "cool", "corners" => "pill", "type" => "sans", "backdrop" => "tint", "surface" => "elevated", "density" => "compact", "inputs" => "filled", "labels" => "default", "buttons" => "soft" },
  "position" => 15
},
      {
  "key" => "inclusive_design",
  "name" => "Inclusive Design",
  "description" => "Best for public-service and finance forms that stay colour-blind friendly.",
  "source_style" => "Inclusive Design",
  "category" => "general",
  "frame" => "document",
  "tokens" => { "accent" => "teal", "neutral" => "neutral", "corners" => "soft", "type" => "sans", "backdrop" => "plain", "surface" => "outline", "density" => "spacious", "inputs" => "outline", "labels" => "bold", "buttons" => "filled" },
  "position" => 16
},
      {
  "key" => "zero_interface",
  "name" => "Zero Interface",
  "description" => "Best for AI and voice-first forms that almost disappear around the fields.",
  "source_style" => "Zero Interface",
  "category" => "general",
  "frame" => "auto",
  "tokens" => { "accent" => "slate", "neutral" => "warm", "corners" => "soft", "type" => "sans", "backdrop" => "plain", "surface" => "flat", "density" => "spacious", "inputs" => "underline", "labels" => "default", "buttons" => "soft" },
  "position" => 17
},
      {
  "key" => "soft_ui",
  "name" => "Soft UI Evolution",
  "description" => "Best for modern enterprise and wellness forms with gentle depth and clearer contrast.",
  "source_style" => "Soft UI Evolution",
  "category" => "general",
  "frame" => "classic",
  "tokens" => { "accent" => "blue", "neutral" => "cool", "corners" => "round", "type" => "geometric", "backdrop" => "tint", "surface" => "soft", "density" => "regular", "inputs" => "filled", "labels" => "default", "buttons" => "soft" },
  "position" => 18
},
      {
  "key" => "neubrutalism",
  "name" => "Neubrutalism",
  "description" => "Best for Gen Z brands and Figma-like tools with thick borders and flat colour.",
  "source_style" => "Neubrutalism",
  "category" => "general",
  "frame" => "spotlight",
  "tokens" => { "accent" => "amber", "neutral" => "neutral", "corners" => "sharp", "type" => "grotesk", "backdrop" => "plain", "surface" => "brutal", "density" => "compact", "inputs" => "outline", "labels" => "bold", "buttons" => "filled" },
  "position" => 19
},
      {
  "key" => "bento_box",
  "name" => "Bento Box Grid",
  "description" => "Best for dashboard-like and feature-grid forms with modular cards.",
  "source_style" => "Bento Box Grid",
  "category" => "general",
  "frame" => "canvas",
  "tokens" => { "accent" => "slate", "neutral" => "neutral", "corners" => "round", "type" => "geometric", "backdrop" => "plain", "surface" => "elevated", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "filled" },
  "position" => 20
},
      {
  "key" => "y2k",
  "name" => "Y2K Aesthetic",
  "description" => "Best for fashion, music and nostalgia forms in chrome pink and cyan.",
  "source_style" => "Y2K Aesthetic",
  "category" => "general",
  "frame" => "cover",
  "tokens" => { "accent" => "violet", "neutral" => "cool", "corners" => "pill", "type" => "expressive", "backdrop" => "mesh", "surface" => "glass", "density" => "regular", "inputs" => "filled", "labels" => "uppercase", "buttons" => "gradient" },
  "position" => 21
},
      {
  "key" => "cyberpunk",
  "name" => "Cyberpunk UI",
  "description" => "Best for gaming, crypto and sci-fi tools that read like a terminal HUD.",
  "source_style" => "Cyberpunk UI",
  "category" => "general",
  "frame" => "sidebar",
  "tokens" => { "accent" => "emerald", "neutral" => "cool", "corners" => "sharp", "type" => "mono", "backdrop" => "midnight", "surface" => "outline", "density" => "compact", "inputs" => "underline", "labels" => "uppercase", "buttons" => "outline" },
  "position" => 22
},
      {
  "key" => "organic_biophilic",
  "name" => "Organic Biophilic",
  "description" => "Best for wellness and sustainability forms with flowing, earthy sections.",
  "source_style" => "Organic Biophilic",
  "category" => "general",
  "frame" => "sections",
  "tokens" => { "accent" => "emerald", "neutral" => "warm", "corners" => "round", "type" => "serif", "backdrop" => "paper", "surface" => "paper", "density" => "spacious", "inputs" => "outline", "labels" => "default", "buttons" => "soft" },
  "position" => 23
},
      {
  "key" => "ai_native",
  "name" => "AI-Native UI",
  "description" => "Best for copilots and conversational tools with almost no chrome.",
  "source_style" => "AI-Native UI",
  "category" => "general",
  "frame" => "auto",
  "tokens" => { "accent" => "indigo", "neutral" => "cool", "corners" => "soft", "type" => "sans", "backdrop" => "plain", "surface" => "elevated", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "filled" },
  "position" => 24
},
      {
  "key" => "memphis",
  "name" => "Memphis Design",
  "description" => "Best for creative agencies and event forms full of 80s geometry.",
  "source_style" => "Memphis Design",
  "category" => "general",
  "frame" => "classic",
  "tokens" => { "accent" => "rose", "neutral" => "warm", "corners" => "sharp", "type" => "expressive", "backdrop" => "dots", "surface" => "brutal", "density" => "regular", "inputs" => "filled", "labels" => "bold", "buttons" => "filled" },
  "position" => 25
},
      {
  "key" => "vaporwave",
  "name" => "Vaporwave",
  "description" => "Best for music and entertainment forms in sunset neon and nostalgia.",
  "source_style" => "Vaporwave",
  "category" => "general",
  "frame" => "hero",
  "tokens" => { "accent" => "violet", "neutral" => "cool", "corners" => "soft", "type" => "display", "backdrop" => "aurora", "surface" => "glass", "density" => "spacious", "inputs" => "underline", "labels" => "uppercase", "buttons" => "gradient" },
  "position" => 26
},
      {
  "key" => "dimensional",
  "name" => "Dimensional Layering",
  "description" => "Best for card-heavy SaaS forms that stack floating panels.",
  "source_style" => "Dimensional Layering",
  "category" => "general",
  "frame" => "sidebar",
  "tokens" => { "accent" => "indigo", "neutral" => "cool", "corners" => "soft", "type" => "sans", "backdrop" => "tint", "surface" => "elevated", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "filled" },
  "position" => 27
},
      {
  "key" => "exaggerated_minimalism",
  "name" => "Exaggerated Minimalism",
  "description" => "Best for fashion and luxury forms that shout with type and empty space.",
  "source_style" => "Exaggerated Minimalism",
  "category" => "general",
  "frame" => "cover",
  "tokens" => { "accent" => "slate", "neutral" => "neutral", "corners" => "sharp", "type" => "grotesk", "backdrop" => "plain", "surface" => "flat", "density" => "spacious", "inputs" => "underline", "labels" => "uppercase", "buttons" => "outline" },
  "position" => 28
},
      {
  "key" => "kinetic_typography",
  "name" => "Kinetic Typography",
  "description" => "Best for campaign and storytelling forms led by oversized type.",
  "source_style" => "Kinetic Typography",
  "category" => "general",
  "frame" => "hero",
  "tokens" => { "accent" => "rose", "neutral" => "neutral", "corners" => "sharp", "type" => "display", "backdrop" => "gradient", "surface" => "flat", "density" => "compact", "inputs" => "underline", "labels" => "bold", "buttons" => "outline" },
  "position" => 29
},
      {
  "key" => "parallax",
  "name" => "Parallax Storytelling",
  "description" => "Best for long brand stories split into named sections as the visitor scrolls.",
  "source_style" => "Parallax Storytelling",
  "category" => "general",
  "frame" => "sections",
  "tokens" => { "accent" => "teal", "neutral" => "warm", "corners" => "soft", "type" => "serif", "backdrop" => "gradient", "surface" => "elevated", "density" => "spacious", "inputs" => "outline", "labels" => "default", "buttons" => "soft" },
  "position" => 30
},
      {
  "key" => "swiss_modernism",
  "name" => "Swiss Modernism 2.0",
  "description" => "Best for corporate, museum and editorial forms on a strict modular grid.",
  "source_style" => "Swiss Modernism 2.0",
  "category" => "general",
  "frame" => "editorial",
  "tokens" => { "accent" => "slate", "neutral" => "neutral", "corners" => "sharp", "type" => "grotesk", "backdrop" => "plain", "surface" => "flat", "density" => "spacious", "inputs" => "underline", "labels" => "uppercase", "buttons" => "outline" },
  "position" => 31
},
      {
  "key" => "hud_scifi",
  "name" => "HUD / Sci-Fi FUI",
  "description" => "Best for space-tech and cybersecurity forms that feel like a cockpit overlay.",
  "source_style" => "HUD / Sci-Fi FUI",
  "category" => "general",
  "frame" => "sidebar",
  "tokens" => { "accent" => "teal", "neutral" => "cool", "corners" => "sharp", "type" => "technical", "backdrop" => "midnight", "surface" => "outline", "density" => "compact", "inputs" => "underline", "labels" => "uppercase", "buttons" => "outline" },
  "position" => 32
},
      {
  "key" => "pixel_art",
  "name" => "Pixel Art",
  "description" => "Best for indie games, retro tools and nostalgia marketing forms.",
  "source_style" => "Pixel Art",
  "category" => "general",
  "frame" => "classic",
  "tokens" => { "accent" => "indigo", "neutral" => "neutral", "corners" => "sharp", "type" => "mono", "backdrop" => "grid", "surface" => "brutal", "density" => "compact", "inputs" => "outline", "labels" => "bold", "buttons" => "filled" },
  "position" => 33
},
      {
  "key" => "bento_grids",
  "name" => "Bento Grids",
  "description" => "Best for Apple-like feature summaries and tidy multi-column forms.",
  "source_style" => "Bento Grids",
  "category" => "general",
  "frame" => "canvas",
  "tokens" => { "accent" => "blue", "neutral" => "cool", "corners" => "round", "type" => "geometric", "backdrop" => "plain", "surface" => "elevated", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "soft" },
  "position" => 34
},
      {
  "key" => "spatial_ui",
  "name" => "Spatial UI (VisionOS)",
  "description" => "Best for immersive and spatial-computing forms on frosted panes.",
  "source_style" => "Spatial UI (VisionOS)",
  "category" => "general",
  "frame" => "hero",
  "tokens" => { "accent" => "indigo", "neutral" => "cool", "corners" => "round", "type" => "sans", "backdrop" => "aurora", "surface" => "glass", "density" => "spacious", "inputs" => "outline", "labels" => "default", "buttons" => "soft" },
  "position" => 35
},
      {
  "key" => "eink_paper",
  "name" => "E-Ink / Paper",
  "description" => "Best for reading, journals and slow forms that should feel like ink on paper.",
  "source_style" => "E-Ink / Paper",
  "category" => "general",
  "frame" => "editorial",
  "tokens" => { "accent" => "slate", "neutral" => "warm", "corners" => "sharp", "type" => "serif", "backdrop" => "paper", "surface" => "paper", "density" => "spacious", "inputs" => "underline", "labels" => "default", "buttons" => "outline" },
  "position" => 36
},
      {
  "key" => "gen_z_chaos",
  "name" => "Gen Z Chaos / Maximalism",
  "description" => "Best for loud lifestyle and viral campaign forms that clash on purpose.",
  "source_style" => "Gen Z Chaos / Maximalism",
  "category" => "general",
  "frame" => "canvas",
  "tokens" => { "accent" => "rose", "neutral" => "neutral", "corners" => "sharp", "type" => "expressive", "backdrop" => "dots", "surface" => "brutal", "density" => "compact", "inputs" => "filled", "labels" => "bold", "buttons" => "gradient" },
  "position" => 37
},
      {
  "key" => "biomimetic",
  "name" => "Biomimetic / Organic 2.0",
  "description" => "Best for biotech and generative forms that feel cellular and alive.",
  "source_style" => "Biomimetic / Organic 2.0",
  "category" => "general",
  "frame" => "sections",
  "tokens" => { "accent" => "emerald", "neutral" => "cool", "corners" => "pill", "type" => "elegant", "backdrop" => "mesh", "surface" => "clay", "density" => "spacious", "inputs" => "filled", "labels" => "default", "buttons" => "soft" },
  "position" => 38
},
      {
  "key" => "anti_polish",
  "name" => "Anti-Polish / Raw Aesthetic",
  "description" => "Best for artist and handmade-brand forms that should look unfinished on purpose.",
  "source_style" => "Anti-Polish / Raw Aesthetic",
  "category" => "general",
  "frame" => "editorial",
  "tokens" => { "accent" => "amber", "neutral" => "warm", "corners" => "sharp", "type" => "serif", "backdrop" => "paper", "surface" => "paper", "density" => "regular", "inputs" => "underline", "labels" => "default", "buttons" => "outline" },
  "position" => 39
},
      {
  "key" => "tactile_digital",
  "name" => "Tactile Digital / Deformable UI",
  "description" => "Best for playful consumer and gaming forms with squishy, physical controls.",
  "source_style" => "Tactile Digital / Deformable UI",
  "category" => "general",
  "frame" => "classic",
  "tokens" => { "accent" => "rose", "neutral" => "cool", "corners" => "pill", "type" => "geometric", "backdrop" => "tint", "surface" => "clay", "density" => "regular", "inputs" => "filled", "labels" => "default", "buttons" => "filled" },
  "position" => 40
},
      {
  "key" => "nature_distilled",
  "name" => "Nature Distilled",
  "description" => "Best for artisan, spa and organic-product forms in terracotta and sand.",
  "source_style" => "Nature Distilled",
  "category" => "general",
  "frame" => "sections",
  "tokens" => { "accent" => "amber", "neutral" => "warm", "corners" => "soft", "type" => "serif", "backdrop" => "paper", "surface" => "paper", "density" => "spacious", "inputs" => "outline", "labels" => "default", "buttons" => "soft" },
  "position" => 41
},
      {
  "key" => "interactive_cursor",
  "name" => "Interactive Cursor Design",
  "description" => "Best for agency and portfolio forms where hover and focus do the talking.",
  "source_style" => "Interactive Cursor Design",
  "category" => "general",
  "frame" => "auto",
  "tokens" => { "accent" => "indigo", "neutral" => "neutral", "corners" => "round", "type" => "grotesk", "backdrop" => "plain", "surface" => "elevated", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "outline" },
  "position" => 42
},
      {
  "key" => "voice_first",
  "name" => "Voice-First Multimodal",
  "description" => "Best for assistants and hands-free tools that keep the form almost invisible.",
  "source_style" => "Voice-First Multimodal",
  "category" => "general",
  "frame" => "minimal",
  "tokens" => { "accent" => "violet", "neutral" => "cool", "corners" => "pill", "type" => "sans", "backdrop" => "plain", "surface" => "soft", "density" => "spacious", "inputs" => "underline", "labels" => "default", "buttons" => "soft" },
  "position" => 43
},
      {
  "key" => "product_preview",
  "name" => "3D Product Preview",
  "description" => "Best for commerce configurators that sit beside a product preview.",
  "source_style" => "3D Product Preview",
  "category" => "general",
  "frame" => "cover",
  "tokens" => { "accent" => "slate", "neutral" => "neutral", "corners" => "round", "type" => "geometric", "backdrop" => "plain", "surface" => "elevated", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "filled" },
  "position" => 44
},
      {
  "key" => "gradient_mesh",
  "name" => "Gradient Mesh / Aurora Evolved",
  "description" => "Best for fashion and music heroes washed in complex multi-stop colour.",
  "source_style" => "Gradient Mesh / Aurora Evolved",
  "category" => "general",
  "frame" => "hero",
  "tokens" => { "accent" => "violet", "neutral" => "cool", "corners" => "round", "type" => "display", "backdrop" => "mesh", "surface" => "glass", "density" => "spacious", "inputs" => "outline", "labels" => "default", "buttons" => "gradient" },
  "position" => 45
},
      {
  "key" => "editorial_magazine",
  "name" => "Editorial Grid / Magazine",
  "description" => "Best for journalism and long-form forms that read like a magazine spread.",
  "source_style" => "Editorial Grid / Magazine",
  "category" => "general",
  "frame" => "editorial",
  "tokens" => { "accent" => "slate", "neutral" => "neutral", "corners" => "sharp", "type" => "serif", "backdrop" => "plain", "surface" => "flat", "density" => "spacious", "inputs" => "underline", "labels" => "default", "buttons" => "outline" },
  "position" => 46
},
      {
  "key" => "chromatic_aberration",
  "name" => "Chromatic Aberration / RGB Split",
  "description" => "Best for nightlife, music and glitch-tech forms with RGB split energy.",
  "source_style" => "Chromatic Aberration / RGB Split",
  "category" => "general",
  "frame" => "spotlight",
  "tokens" => { "accent" => "rose", "neutral" => "cool", "corners" => "sharp", "type" => "mono", "backdrop" => "midnight", "surface" => "outline", "density" => "compact", "inputs" => "underline", "labels" => "uppercase", "buttons" => "outline" },
  "position" => 47
},
      {
  "key" => "vintage_analog",
  "name" => "Vintage Analog / Retro Film",
  "description" => "Best for photography, vinyl and nostalgia forms with analog warmth.",
  "source_style" => "Vintage Analog / Retro Film",
  "category" => "general",
  "frame" => "document",
  "tokens" => { "accent" => "amber", "neutral" => "warm", "corners" => "soft", "type" => "serif", "backdrop" => "paper", "surface" => "paper", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "soft" },
  "position" => 48
},
      {
  "key" => "hero_centric",
  "name" => "Hero-Centric Design",
  "description" => "Best for SaaS and product-launch landing forms under a large brand banner.",
  "source_style" => "Hero-Centric Design",
  "category" => "landing",
  "frame" => "hero",
  "tokens" => { "accent" => "indigo", "neutral" => "cool", "corners" => "soft", "type" => "sans", "backdrop" => "gradient", "surface" => "elevated", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "filled" },
  "position" => 49
},
      {
  "key" => "conversion_optimized",
  "name" => "Conversion-Optimized",
  "description" => "Best for trial and lead-gen forms that keep a single high-contrast action.",
  "source_style" => "Conversion-Optimized",
  "category" => "landing",
  "frame" => "cover",
  "tokens" => { "accent" => "emerald", "neutral" => "neutral", "corners" => "soft", "type" => "sans", "backdrop" => "tint", "surface" => "elevated", "density" => "compact", "inputs" => "outline", "labels" => "bold", "buttons" => "filled" },
  "position" => 50
},
      {
  "key" => "feature_showcase",
  "name" => "Feature-Rich Showcase",
  "description" => "Best for enterprise software landings that walk features section by section.",
  "source_style" => "Feature-Rich Showcase",
  "category" => "landing",
  "frame" => "sections",
  "tokens" => { "accent" => "blue", "neutral" => "cool", "corners" => "round", "type" => "geometric", "backdrop" => "plain", "surface" => "elevated", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "gradient" },
  "position" => 51
},
      {
  "key" => "minimal_direct",
  "name" => "Minimal & Direct",
  "description" => "Best for indie and consulting landings that ask for almost nothing.",
  "source_style" => "Minimal & Direct",
  "category" => "landing",
  "frame" => "minimal",
  "tokens" => { "accent" => "slate", "neutral" => "neutral", "corners" => "sharp", "type" => "grotesk", "backdrop" => "plain", "surface" => "flat", "density" => "spacious", "inputs" => "underline", "labels" => "uppercase", "buttons" => "outline" },
  "position" => 52
},
      {
  "key" => "social_proof",
  "name" => "Social Proof-Focused",
  "description" => "Best for B2B landings that sit the form beside trust highlights.",
  "source_style" => "Social Proof-Focused",
  "category" => "landing",
  "frame" => "spotlight",
  "tokens" => { "accent" => "blue", "neutral" => "cool", "corners" => "soft", "type" => "sans", "backdrop" => "tint", "surface" => "elevated", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "filled" },
  "position" => 53
},
      {
  "key" => "product_demo",
  "name" => "Interactive Product Demo",
  "description" => "Best for software landings that walk the visitor through the product in steps.",
  "source_style" => "Interactive Product Demo",
  "category" => "landing",
  "frame" => "stepper",
  "tokens" => { "accent" => "indigo", "neutral" => "cool", "corners" => "round", "type" => "technical", "backdrop" => "grid", "surface" => "outline", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "filled" },
  "position" => 54
},
      {
  "key" => "trust_authority",
  "name" => "Trust & Authority",
  "description" => "Best for healthcare and finance landings that must feel credentialed.",
  "source_style" => "Trust & Authority",
  "category" => "landing",
  "frame" => "document",
  "tokens" => { "accent" => "blue", "neutral" => "cool", "corners" => "soft", "type" => "serif", "backdrop" => "plain", "surface" => "outline", "density" => "spacious", "inputs" => "outline", "labels" => "default", "buttons" => "filled" },
  "position" => 55
},
      {
  "key" => "storytelling",
  "name" => "Storytelling-Driven",
  "description" => "Best for mission-driven brand stories told across named sections.",
  "source_style" => "Storytelling-Driven",
  "category" => "landing",
  "frame" => "sections",
  "tokens" => { "accent" => "rose", "neutral" => "warm", "corners" => "soft", "type" => "display", "backdrop" => "gradient", "surface" => "elevated", "density" => "spacious", "inputs" => "outline", "labels" => "default", "buttons" => "soft" },
  "position" => 56
},
      {
  "key" => "bauhaus",
  "name" => "Bauhaus",
  "description" => "Best for branding-forward mobile onboarding with primary colour and hard shadow.",
  "source_style" => "Bauhaus (\u5305\u8c6a\u65af)",
  "category" => "mobile",
  "frame" => "classic",
  "tokens" => { "accent" => "rose", "neutral" => "neutral", "corners" => "sharp", "type" => "grotesk", "backdrop" => "plain", "surface" => "brutal", "density" => "compact", "inputs" => "outline", "labels" => "bold", "buttons" => "filled" },
  "position" => 57
},
      {
  "key" => "minimalist_monochrome",
  "name" => "Minimalist Monochrome",
  "description" => "Best for luxury fashion and editorial mobile forms in pure black and white.",
  "source_style" => "Minimalist Monochrome",
  "category" => "mobile",
  "frame" => "minimal",
  "tokens" => { "accent" => "slate", "neutral" => "neutral", "corners" => "sharp", "type" => "grotesk", "backdrop" => "plain", "surface" => "flat", "density" => "spacious", "inputs" => "underline", "labels" => "uppercase", "buttons" => "outline" },
  "position" => 58
},
      {
  "key" => "cinema_dark",
  "name" => "Modern Dark (Cinema Mobile)",
  "description" => "Best for fintech and media mobile forms on cinematic deep black.",
  "source_style" => "Modern Dark (Cinema Mobile)",
  "category" => "mobile",
  "frame" => "spotlight",
  "tokens" => { "accent" => "indigo", "neutral" => "cool", "corners" => "soft", "type" => "sans", "backdrop" => "ink", "surface" => "glass", "density" => "regular", "inputs" => "filled", "labels" => "default", "buttons" => "soft" },
  "position" => 59
},
      {
  "key" => "saas_mobile",
  "name" => "SaaS Mobile (High-Tech Boutique)",
  "description" => "Best for B2B SaaS and fintech companion apps with electric blue polish.",
  "source_style" => "SaaS Mobile (High-Tech Boutique)",
  "category" => "mobile",
  "frame" => "classic",
  "tokens" => { "accent" => "blue", "neutral" => "cool", "corners" => "round", "type" => "geometric", "backdrop" => "tint", "surface" => "glass", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "gradient" },
  "position" => 60
},
      {
  "key" => "terminal_cli",
  "name" => "Terminal CLI (Mobile)",
  "description" => "Best for developer, Web3 and hacker-culture mobile tools.",
  "source_style" => "Terminal CLI (Mobile)",
  "category" => "mobile",
  "frame" => "document",
  "tokens" => { "accent" => "emerald", "neutral" => "cool", "corners" => "sharp", "type" => "mono", "backdrop" => "ink", "surface" => "flat", "density" => "compact", "inputs" => "underline", "labels" => "uppercase", "buttons" => "outline" },
  "position" => 61
},
      {
  "key" => "kinetic_brutalism",
  "name" => "Kinetic Brutalism (Mobile)",
  "description" => "Best for music and culture flagship mobile forms with acid type.",
  "source_style" => "Kinetic Brutalism (Mobile)",
  "category" => "mobile",
  "frame" => "cover",
  "tokens" => { "accent" => "amber", "neutral" => "neutral", "corners" => "sharp", "type" => "grotesk", "backdrop" => "plain", "surface" => "brutal", "density" => "compact", "inputs" => "outline", "labels" => "uppercase", "buttons" => "filled" },
  "position" => 62
},
      {
  "key" => "flat_mobile",
  "name" => "Flat Design Mobile (Touch-First)",
  "description" => "Best for cross-platform mobile dashboards that stay 2D and tap-friendly.",
  "source_style" => "Flat Design Mobile (Touch-First)",
  "category" => "mobile",
  "frame" => "classic",
  "tokens" => { "accent" => "blue", "neutral" => "neutral", "corners" => "soft", "type" => "sans", "backdrop" => "plain", "surface" => "flat", "density" => "regular", "inputs" => "filled", "labels" => "default", "buttons" => "filled" },
  "position" => 63
},
      {
  "key" => "material_you",
  "name" => "Material You (MD3 Mobile)",
  "description" => "Best for Android-ecosystem apps with tonal surfaces and pill controls.",
  "source_style" => "Material You (MD3 Mobile)",
  "category" => "mobile",
  "frame" => "classic",
  "tokens" => { "accent" => "violet", "neutral" => "cool", "corners" => "pill", "type" => "sans", "backdrop" => "tint", "surface" => "elevated", "density" => "regular", "inputs" => "filled", "labels" => "default", "buttons" => "filled" },
  "position" => 64
},
      {
  "key" => "neo_brutalism",
  "name" => "Neo Brutalism (Mobile)",
  "description" => "Best for Gen Z creative tools with cream grounds and sticker-thick borders.",
  "source_style" => "Neo Brutalism (Mobile)",
  "category" => "mobile",
  "frame" => "spotlight",
  "tokens" => { "accent" => "rose", "neutral" => "warm", "corners" => "sharp", "type" => "expressive", "backdrop" => "plain", "surface" => "brutal", "density" => "compact", "inputs" => "outline", "labels" => "bold", "buttons" => "filled" },
  "position" => 65
},
      {
  "key" => "bold_typography",
  "name" => "Bold Typography (Mobile Poster)",
  "description" => "Best for reading-focused and event mobile pages led by poster type.",
  "source_style" => "Bold Typography (Mobile Poster)",
  "category" => "mobile",
  "frame" => "cover",
  "tokens" => { "accent" => "slate", "neutral" => "neutral", "corners" => "sharp", "type" => "display", "backdrop" => "plain", "surface" => "flat", "density" => "spacious", "inputs" => "underline", "labels" => "bold", "buttons" => "outline" },
  "position" => 66
},
      {
  "key" => "academia",
  "name" => "Academia (Scholarly Mobile)",
  "description" => "Best for knowledge and deep-reading mobile forms in mahogany and parchment.",
  "source_style" => "Academia (Scholarly Mobile)",
  "category" => "mobile",
  "frame" => "document",
  "tokens" => { "accent" => "amber", "neutral" => "warm", "corners" => "soft", "type" => "serif", "backdrop" => "paper", "surface" => "paper", "density" => "spacious", "inputs" => "outline", "labels" => "default", "buttons" => "soft" },
  "position" => 67
},
      {
  "key" => "cyberpunk_hud",
  "name" => "Cyberpunk Mobile HUD",
  "description" => "Best for gaming and crypto companion apps with neon HUD chrome.",
  "source_style" => "Cyberpunk Mobile HUD",
  "category" => "mobile",
  "frame" => "sidebar",
  "tokens" => { "accent" => "violet", "neutral" => "cool", "corners" => "sharp", "type" => "technical", "backdrop" => "midnight", "surface" => "outline", "density" => "compact", "inputs" => "underline", "labels" => "uppercase", "buttons" => "outline" },
  "position" => 68
},
      {
  "key" => "bitcoin_defi",
  "name" => "Bitcoin DeFi (Mobile)",
  "description" => "Best for wallets, NFT markets and DeFi dashboards in digital gold.",
  "source_style" => "Bitcoin DeFi (Mobile)",
  "category" => "mobile",
  "frame" => "classic",
  "tokens" => { "accent" => "amber", "neutral" => "warm", "corners" => "round", "type" => "technical", "backdrop" => "gradient", "surface" => "glass", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "gradient" },
  "position" => 69
},
      {
  "key" => "clay_mobile",
  "name" => "Claymorphism (Mobile)",
  "description" => "Best for education and teen social mobile forms with candy-like clay controls.",
  "source_style" => "Claymorphism (Mobile)",
  "category" => "mobile",
  "frame" => "classic",
  "tokens" => { "accent" => "violet", "neutral" => "cool", "corners" => "round", "type" => "geometric", "backdrop" => "tint", "surface" => "clay", "density" => "regular", "inputs" => "filled", "labels" => "default", "buttons" => "filled" },
  "position" => 70
},
      {
  "key" => "enterprise_saas",
  "name" => "Enterprise SaaS (Mobile)",
  "description" => "Best for B2B and government mobile admin forms that must feel trustworthy.",
  "source_style" => "Enterprise SaaS (Mobile)",
  "category" => "mobile",
  "frame" => "sidebar",
  "tokens" => { "accent" => "indigo", "neutral" => "cool", "corners" => "soft", "type" => "sans", "backdrop" => "plain", "surface" => "elevated", "density" => "regular", "inputs" => "outline", "labels" => "default", "buttons" => "filled" },
  "position" => 71
},
      {
  "key" => "sketch_hand_drawn",
  "name" => "Sketch Hand-Drawn (Mobile)",
  "description" => "Best for lo-fi creative and education mobile forms that look hand-sketched.",
  "source_style" => "Sketch Hand-Drawn (Mobile)",
  "category" => "mobile",
  "frame" => "editorial",
  "tokens" => { "accent" => "rose", "neutral" => "warm", "corners" => "sharp", "type" => "expressive", "backdrop" => "paper", "surface" => "paper", "density" => "regular", "inputs" => "underline", "labels" => "default", "buttons" => "outline" },
  "position" => 72
},
      {
  "key" => "neu_mobile",
  "name" => "Neumorphism (Mobile)",
  "description" => "Best for smart-home and health-monitor mobile forms with extruded clay surfaces.",
  "source_style" => "Neumorphism (Mobile)",
  "category" => "mobile",
  "frame" => "minimal",
  "tokens" => { "accent" => "violet", "neutral" => "cool", "corners" => "round", "type" => "sans", "backdrop" => "plain", "surface" => "soft", "density" => "regular", "inputs" => "filled", "labels" => "default", "buttons" => "soft" },
  "position" => 73
}
    ].map(&:freeze).freeze

    # Inserts missing keys only; concurrent syncs and owner edits are left
    # alone by the unique key index (ON CONFLICT DO NOTHING).
    def self.sync!
      inserted = PageSkeleton.insert_all(ENTRIES.map(&:to_h), unique_by: :key)
      PageSkeleton.expire_styles if inserted.rows.any?
    end
  end
end
