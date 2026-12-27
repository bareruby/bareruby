# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # An exception is a pointer to an object in exception_area, so an exception that is raised again stays the
          # same object. Raising a second exception while one is handled stops the program.
          EXCEPTION_HEADER = <<~CPP
            #pragma once
            #include <cstddef>
            #include <exception>
            #include <new>
            namespace BareRuby {
            alignas(std::max_align_t) inline unsigned char exception_area[256];
            inline std::size_t exception_top = 0;
            inline const void* handled = nullptr;
            inline const void* current = nullptr;
            // C++ hands the place of the throw to a catch clause, also after a move took the exception elsewhere.
            struct Moved {
              const void* from;
              void* to;
            };
            inline Moved moved{};
            template <typename T>
            T* allocate_exception() {
              std::size_t start = (exception_top + alignof(T) - 1) / alignof(T) * alignof(T);
              if (start + sizeof(T) > sizeof(exception_area)) std::terminate();
              exception_top = start + sizeof(T);
              if (moved.from == &exception_area[start]) moved = {};
              return new (&exception_area[start]) T{};
            }
            template <typename T>
            T* moved_exception(T* exception) {
              return moved.from == exception ? static_cast<T*>(moved.to) : exception;
            }
            inline void* allocate_exception_bytes(std::size_t size, std::size_t alignment = 1) {
              std::size_t start = (exception_top + alignment - 1) / alignment * alignment;
              if (start > sizeof(exception_area) || size > sizeof(exception_area) - start) std::terminate();
              exception_top = start + size;
              return &exception_area[start];
            }
            struct Handling {
              const void* outer = handled;
              const void* outer_current = current;
              explicit Handling(const void* exception) { handled = current = exception; }
              ~Handling() { handled = outer; current = outer_current; }
            };
            struct Rescued {
              const void* outer = current;
              Rescued() { current = nullptr; }
              ~Rescued() { current = outer; }
            };
            }
          CPP
        end
      end
    end
  end
end
