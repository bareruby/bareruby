#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct ArgumentError_1;
struct Object {};
struct ArgumentError_1 {
  int32_t code{};
};
::BareRuby::Nilable<int32_t> count_6{};
::BareRuby::aot::ArgumentError_1* kept_7{};
[[noreturn]] void fail_ArgumentError_2(::BareRuby::aot::ArgumentError_1*);
int32_t code_3(::BareRuby::aot::ArgumentError_1*);
::BareRuby::aot::ArgumentError_1* initialize_4(::BareRuby::aot::ArgumentError_1*, ::BareRuby::aot::ArgumentError_1*);
::BareRuby::Nilable<int32_t> maybe_5(::BareRuby::aot::Object*, bool);
[[noreturn]] void fail_ArgumentError_2(::BareRuby::aot::ArgumentError_1* region_8) {
  if (::BareRuby::handled != nullptr) std::terminate();
  *region_8 = ::BareRuby::aot::ArgumentError_1{};
  ::BareRuby::aot::initialize_4(region_8, region_8);
  throw region_8;
}
int32_t code_3(::BareRuby::aot::ArgumentError_1* self_9) {
  return self_9->code;
}
::BareRuby::aot::ArgumentError_1* initialize_4(::BareRuby::aot::ArgumentError_1* self_10, ::BareRuby::aot::ArgumentError_1* region_11) {
  ::BareRuby::Nilable<int32_t> arg_12{};
  count_6 = ::BareRuby::Nilable<int32_t>{true, (arg_12 = count_6, (arg_12.present ? static_cast<void>(0) : ::BareRuby::aot::fail_ArgumentError_2(region_11)), ::BareRuby::Integer::plus(arg_12.value, 1))};
  self_10->code = count_6.value;
  if (::BareRuby::Integer::same(count_6.value, 2)) {
    return nullptr;
  } else {
    return (kept_7 = self_10);
  }
}
::BareRuby::Nilable<int32_t> maybe_5(::BareRuby::aot::Object* self_13, bool flag_14) {
  if (flag_14) {
    return ::BareRuby::Nilable<int32_t>{true, 3};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  ::BareRuby::aot::ArgumentError_1 region_15{};
  ::BareRuby::aot::ArgumentError_1 region_16{};
  try {
    {
      ::BareRuby::aot::Object* self_17{&main_object};
      int32_t i_18{};
      ::BareRuby::Nilable<int32_t> arg_19{};
      ::BareRuby::aot::count_6 = ::BareRuby::Nilable<int32_t>{true, 0};
      ::BareRuby::aot::kept_7 = nullptr;
      i_18 = 0;
      while (::BareRuby::Integer::less(i_18, 4)) {
        {
          const std::size_t top_23 = ::BareRuby::exception_top;
          try {
            ::BareRuby::Object::show((arg_19 = ::BareRuby::aot::maybe_5(self_17, ::BareRuby::Integer::same(i_18, 0)), (arg_19.present ? static_cast<void>(0) : ::BareRuby::aot::fail_ArgumentError_2(::BareRuby::moving::chosen({&region_15, &region_16}, ::BareRuby::moving::unused({{&region_15}, {&region_16}}, {::BareRuby::aot::kept_7})))), ::BareRuby::Integer::plus(arg_19.value, 1)));
          } catch (::BareRuby::aot::ArgumentError_1* exception_20) {
            ::BareRuby::Handling handling_21{exception_20};
            ::BareRuby::aot::ArgumentError_1* kept_22{};
            kept_22 = ::BareRuby::aot::kept_7;
            ::BareRuby::Object::show((kept_22 != nullptr ? ::BareRuby::aot::code_3(kept_22) : 0));
            ::BareRuby::exception_top = top_23;
          }
        }
        i_18 = ::BareRuby::Integer::plus(i_18, 1);
      }
    }
  } catch (...) {
    std::terminate();
  }
}
