# frozen_string_literal: true

require_relative "htmseek/ward"

Htmseek.register("htmseek-ward", title: "Ward", role: "Reads case notes, for the tests") { it.domain Htmseek::Ward::DOMAIN }
