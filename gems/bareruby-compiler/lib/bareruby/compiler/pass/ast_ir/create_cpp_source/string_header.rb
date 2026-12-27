# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # The parts are empty unless the program moves strings.
          STRING_HEADER = <<~CPP
            #pragma once
            #include <array>
            #include <cstddef>
            #include <cstdint>
            #include <cstring>
            %<include>snamespace BareRuby {
            struct String%<base>s {
              const char* bytes;
              int32_t length;
            %<constructors>s};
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
                if (part->length > 0) std::memcpy(bytes + length, part->bytes, part->length);
                length += part->length;
              }
              return {bytes, length};
            }
            template <std::size_t NameLength>
            struct NamedText {
              std::array<char, NameLength + 2 * sizeof(void*) + 6> bytes;
              String string;
              template <typename T>
              String* write(const char* name, T object) {
                std::uintptr_t digits = 0;
                std::memcpy(&digits, &object, sizeof object < sizeof digits ? sizeof object : sizeof digits);
                std::memcpy(&bytes[0], "#<", 2);
                std::memcpy(&bytes[2], name, NameLength);
                std::memcpy(&bytes[NameLength + 2], ":0x", 3);
                for (std::size_t index = bytes.size() - 2; index > NameLength + 4; index--, digits /= 16) {
                  bytes[index] = "0123456789abcdef"[digits %% 16];
                }
                bytes.back() = '>';
                string = {bytes.data(), static_cast<int32_t>(bytes.size())};
                return &string;
              }
            };
            %<functions>s}
          CPP
        end
      end
    end
  end
end
