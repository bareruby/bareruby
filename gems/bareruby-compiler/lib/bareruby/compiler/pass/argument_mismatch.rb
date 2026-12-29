# frozen_string_literal: true

require_relative "../pass"
require_relative "block_binding"

module BareRuby
  module Compiler
    module Pass
      # Tells why a definition does not take the arguments of a call. The names are the ones of the arguments in their
      # order, with nil for each positional argument.
      module ArgumentMismatch
        module_function

        # The message of the error that Ruby raises for the call, or nil when the definition takes the arguments.
        def mismatch(definition, names)
          range = positional_range(definition)
          given = names.count(nil)
          return count_mismatch(given, range) unless BlockBinding.loose?(definition) || range.cover?(given)
          return if definition in { forwarding: true }

          keyword_mismatch("missing", missing_keywords(definition, names)) ||
            keyword_mismatch("unknown", unknown_keywords(definition, names))
        end

        def count_mismatch(given, range)
          expected = range.end ? range.minmax.uniq.join("..") : "#{range.begin}+"
          "wrong number of arguments (given #{given}, expected #{expected})"
        end

        def keyword_mismatch(problem, names)
          "#{problem} keyword#{"s" if names.size > 1}: #{names.map(&:inspect).join(", ")}" if names.any?
        end

        # The parameters that a forwarding method takes for one call have no span, and another call may pass others.
        def positional_range(definition)
          forwarding = (definition in { forwarding: true })
          parameters = definition.positional_parameters.to_a
          parameters = parameters.select(&:span) if forwarding
          required = parameters.count { it.value.empty? }
          required..(parameters.size unless forwarding)
        end

        def missing_keywords(definition, names)
          definition.keyword_parameters.select { it.value.empty? }.map { it.variable.name } - names
        end

        def unknown_keywords(definition, names)
          names.compact - definition.keyword_parameters.map { it.variable.name }
        end

        private_class_method :count_mismatch, :keyword_mismatch, :positional_range, :missing_keywords, :unknown_keywords
      end
    end
  end
end
