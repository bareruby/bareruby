# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          MOVING_HEADER = <<~CPP
            #pragma once
            #include <cstddef>
            #include <cstdint>
            #include <exception>
            #include <initializer_list>
            namespace BareRuby::moving {
            struct Region {
              const void* start;
              std::size_t size;
              template <typename T>
              Region(const T* region) : start{region}, size{sizeof(T)} {}
              bool contains(const void* object) const {
                return reinterpret_cast<std::uintptr_t>(object) - reinterpret_cast<std::uintptr_t>(start) < size;
              }
            };
            inline bool used(std::initializer_list<Region> regions, std::initializer_list<const void*> objects) {
              for (const Region& region : regions)
                for (const void* object : objects)
                  if (region.contains(object)) return true;
              return false;
            }
            inline std::size_t unused(std::initializer_list<std::initializer_list<Region>> candidates,
                                      std::initializer_list<const void*> objects) {
              std::size_t choice = 0;
              for (const std::initializer_list<Region>& regions : candidates) {
                if (!used(regions, objects)) return choice;
                choice++;
              }
              std::terminate();
            }
            template <typename T>
            T* chosen(std::initializer_list<T*> regions, std::size_t choice) {
              return regions.begin()[choice];
            }
            }
          CPP
        end
      end
    end
  end
end
