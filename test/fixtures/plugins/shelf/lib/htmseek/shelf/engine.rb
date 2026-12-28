# frozen_string_literal: true

module Htmseek
  module Shelf
    # The controllers and routes, for when Rails is there. Its routes are
    # mounted by the core at /c/:collection/api/x/shelf.
    class Engine < Rails::Engine
      isolate_namespace Htmseek::Shelf
    end
  end
end
