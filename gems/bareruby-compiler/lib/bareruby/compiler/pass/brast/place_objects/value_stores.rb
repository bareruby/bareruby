# frozen_string_literal: true

require_relative "../../../pass"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          module ValueStores
            module_function

            # Not a sum of each_value, which makes an Enumerator for every value that the searches write.
            def objects_size(stores)
              size = stores.size
              stores.each_value { size += it.size }
              size
            end

            # The stores of a value are what keeps the value, each with the objects that take the value there.
            def add_objects(stores, added)
              added.each { |keeper, objects| stores[keeper] = stores.fetch(keeper, []) | objects }
            end
          end
        end
      end
    end
  end
end
