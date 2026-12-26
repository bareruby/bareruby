# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          STRING_HEADER = <<~CPP
            #pragma once
            #include <array>
            #include <cstddef>
            #include <cstdint>
            #include <cstring>
            namespace BareRuby {
            struct String {
              const char* bytes;
              int32_t length;
            };
            template <std::size_t Count>
            std::size_t joined_length(const std::array<const String*, Count>& parts) {
              std::size_t length = 0;
              for (const String* part : parts) length += part->length;
              return length;
            }
            template <std::size_t Count>
            String join(const std::array<const String*, Count>& parts, void* region) {
              char* bytes = static_cast<char*>(region);
              int32_t length = 0;
              for (const String* part : parts) {
                std::memcpy(bytes + length, part->bytes, part->length);
                length += part->length;
              }
              return {bytes, length};
            }
            }
          CPP
        end
      end
    end
  end
end
