# frozen_string_literal: true

module Htmseek
  module Core
    # Glowing marks in a dark field. The values of public/css/tokens.css, and
    # the ramp of public/js/charts.js.
    DARK = Theme.new(
      name: "dark", title: "Dark", scheme: :dark,
      tokens: {
        "field" => "#070b13", "panel" => "#0e1522", "raised" => "#162032", "hover" => "#1d2a40",
        "line" => "#24324a", "line-strong" => "#3a4d6d",
        "ink" => "#e9eef6", "ink-2" => "#a3b1c6", "ink-3" => "#7e8da5",
        "document" => "#338ced", "entity" => "#e76624", "tag" => "#00a888", "proposition" => "#8a97ab", "robot" => "#e9eef6",
        "good" => "#0aac23", "warn" => "#d28e05", "bad" => "#eb6263", "link" => "#84b9f3",
        "ramp-1" => "#12233d", "ramp-2" => "#0f4a96", "ramp-3" => "#1b64be", "ramp-4" => "#257de0",
        "ramp-5" => "#519ced", "ramp-6" => "#84b9f3", "ramp-7" => "#cce3fd"
      }.freeze,
      palette: %w[#338ced #e76624 #00a888 #d28e05 #e24d8b #0aac23 #9887ef #eb6263].freeze
    )

    # The same hues on white, dark enough to be read as text, and the ramp the other way round: more is darker
    LIGHT = Theme.new(
      name: "light", title: "Light", scheme: :light,
      tokens: {
        "field" => "#f3f6fa", "panel" => "#ffffff", "raised" => "#e9eef5", "hover" => "#dde5f0",
        "line" => "#d0d9e6", "line-strong" => "#9aabc2",
        "ink" => "#0e1522", "ink-2" => "#42516a", "ink-3" => "#596880",
        "document" => "#1b6cc8", "entity" => "#bd4a0c", "tag" => "#007a62", "proposition" => "#5d6b82", "robot" => "#0e1522",
        "good" => "#077a19", "warn" => "#8f6000", "bad" => "#c4383a", "link" => "#1b5fb0",
        "ramp-1" => "#dfeafb", "ramp-2" => "#b7d3f6", "ramp-3" => "#84b9f3", "ramp-4" => "#519ced",
        "ramp-5" => "#257de0", "ramp-6" => "#1b64be", "ramp-7" => "#0f4a96"
      }.freeze,
      palette: %w[#1b6cc8 #bd4a0c #007a62 #8f6000 #c02a69 #077a19 #6a55cc #c4383a].freeze
    )

    THEMES = [ LIGHT, DARK ].freeze
  end
end
