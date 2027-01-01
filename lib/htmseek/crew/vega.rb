# frozen_string_literal: true

module Htmseek
  module Crew
    # The drawing of a chart in Vega-Lite. A row has the ids of its articles, so
    # that a click on its mark lights them up.
    module Vega
      # Names of colours of the page's theme, which charts.js puts in: no value
      BLUE   = "token:document"
      GREY   = "token:ink-2"
      SERIES = %w[token:c1 token:c2 token:c3].freeze

      module_function

      # @param rows [Array<Hash>] name:, articles:, ids: and for entities type:
      def bars(rows, color)
        by_name  = { field: "name", type: "nominal", sort: nil, title: nil, axis: { labelLimit: 220 } }
        by_count = { field: "articles", type: "quantitative", title: "Articles", axis: nil }
        { width: "container", height: { step: 26 }, data: { values: rows }, encoding: { y: by_name, x: by_count, tooltip: bar_tooltip(rows) },
          layer: [ { mark: { type: "bar", color:, height: 14, cursor: "pointer" } },
                  { mark: { type: "text", align: "left", dx: 6, color: GREY }, encoding: { text: { field: "articles" } } } ] }
      end

      def bar_tooltip(rows)
        [ { field: "name", title: "Name" }, *([ { field: "type", title: "Type" } ] if rows.first.key?(:type)), { field: "articles", title: "Articles" } ]
      end

      # @param rows [Array<Hash>] year:, about:, articles:, of:, ids:
      def year_bars(rows)
        { width: "container", height: 200, data: { values: rows },
          encoding: { x: year_axis, y: count_axis, tooltip: year_tooltip },
          layer: [ { mark: { type: "bar", color: BLUE, width: { band: 0.6 }, cursor: "pointer" } },
                  { mark: { type: "text", baseline: "bottom", dy: -5, color: GREY }, encoding: { text: { field: "articles" } } } ] }
      end

      # @param names [Array<String>] one line for each
      def year_lines(rows, names)
        { width: "container", height: 220, data: { values: rows },
          encoding: { x: year_axis, y: count_axis, tooltip: [ { field: "about", title: "About" }, *year_tooltip ], color: line_colors(names) },
          layer: [ { mark: { type: "line" } }, { mark: { type: "point", cursor: "pointer" } } ] }
      end

      def line_colors(names)
        { field: "about", type: "nominal", title: nil, scale: { domain: names, range: SERIES.first(names.size) }, legend: { orient: "top" } }
      end

      def year_axis    = { field: "year", type: "ordinal", title: nil, axis: { labelAngle: 0, labelOverlap: true } }
      def count_axis   = { field: "articles", type: "quantitative", title: "Articles", axis: { tickMinStep: 1, tickCount: 4, format: "d" } }
      def year_tooltip = [ { field: "year", title: "Year" }, { field: "articles", title: "Articles" }, { field: "of", title: "Of all that year" } ]
    end
  end
end
