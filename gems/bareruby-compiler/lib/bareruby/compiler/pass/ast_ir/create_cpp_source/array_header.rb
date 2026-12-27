# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # The parts are empty unless the program moves arrays.
          ARRAY_HEADER = <<~CPP
            #pragma once
            #include <array>
            #include <cstdint>
            %<include>snamespace BareRuby {
            template <typename T>
            struct Array%<base>s {
              T* elements;
              int32_t length;
              template <typename Index>
              T* at(Index index) const {
                const auto position = index < 0 ? index + length : index;
                return position >= 0 && position < length ? elements + position : nullptr;
              }
            };
            template <typename T, int32_t Capacity>
            struct ArrayRegion {
              std::array<T, Capacity> elements;
              Array<T> array;
              Array<T>* assign(const std::array<T, Capacity>& values) {
                elements = values;
                array = {%<record>selements.data(), Capacity};
                return &array;
              }
            };
            %<functions>s}
          CPP
        end
      end
    end
  end
end
