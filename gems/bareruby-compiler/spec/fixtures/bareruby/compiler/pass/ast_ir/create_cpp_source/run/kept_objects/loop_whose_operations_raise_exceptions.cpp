#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct NoMethodError_1;
struct Object {};
struct NoMethodError_1 {
  ::BareRuby::Nilable<int32_t> code{};
};
::BareRuby::Nilable<int32_t> count_6{};
::BareRuby::aot::NoMethodError_1* kept_7{};
[[noreturn]] void fail_NoMethodError_2(::BareRuby::aot::NoMethodError_1*);
::BareRuby::Nilable<int32_t> code_3(::BareRuby::aot::NoMethodError_1*);
::BareRuby::aot::NoMethodError_1* initialize_4(::BareRuby::aot::NoMethodError_1*, ::BareRuby::aot::NoMethodError_1*);
::BareRuby::Nilable<int32_t> maybe_5(::BareRuby::aot::Object*, bool);
[[noreturn]] void fail_NoMethodError_2(::BareRuby::aot::NoMethodError_1* region_8) {
  if (::BareRuby::handled != nullptr) std::terminate();
  *region_8 = ::BareRuby::aot::NoMethodError_1{};
  ::BareRuby::aot::initialize_4(region_8, region_8);
  throw region_8;
}
::BareRuby::Nilable<int32_t> code_3(::BareRuby::aot::NoMethodError_1* self_9) {
  return self_9->code;
}
::BareRuby::aot::NoMethodError_1* initialize_4(::BareRuby::aot::NoMethodError_1* self_10, ::BareRuby::aot::NoMethodError_1* region_11) {
  ::BareRuby::Nilable<int32_t> arg_12{};
  ::BareRuby::Nilable<int32_t> arg_13{};
  count_6 = ::BareRuby::Nilable<int32_t>{true, (arg_12 = count_6, (arg_12.present ? static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_2(region_11)), ::BareRuby::Integer::plus(arg_12.value, 1))};
  self_10->code = count_6;
  if ((arg_13 = count_6, (arg_13.present ? static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_2(region_11)), ::BareRuby::Integer::same(arg_13.value, 2))) {
    return nullptr;
  } else {
    return (kept_7 = self_10);
  }
}
::BareRuby::Nilable<int32_t> maybe_5(::BareRuby::aot::Object* self_14, bool flag_15) {
  if (flag_15) {
    return ::BareRuby::Nilable<int32_t>{true, 3};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  ::BareRuby::aot::NoMethodError_1 region_16{};
  ::BareRuby::aot::NoMethodError_1 region_17{};
  try {
    {
      ::BareRuby::aot::Object* self_18{&main_object};
      int32_t i_19{};
      ::BareRuby::Nilable<int32_t> arg_20{};
      ::BareRuby::Nilable<int32_t> left_24{};
      ::BareRuby::aot::count_6 = ::BareRuby::Nilable<int32_t>{true, 0};
      ::BareRuby::aot::kept_7 = nullptr;
      i_19 = 0;
      while (::BareRuby::Integer::less(i_19, 4)) {
        {
          const std::size_t top_25 = ::BareRuby::exception_top;
          try {
            ::BareRuby::Object::show((arg_20 = ::BareRuby::aot::maybe_5(self_18, ::BareRuby::Integer::same(i_19, 0)), (arg_20.present ? static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_2(::BareRuby::moving::chosen({&region_16, &region_17}, ::BareRuby::moving::unused({{&region_16}, {&region_17}}, {::BareRuby::aot::kept_7})))), ::BareRuby::Integer::plus(arg_20.value, 1)));
          } catch (::BareRuby::aot::NoMethodError_1* exception_21) {
            ::BareRuby::Handling handling_22{exception_21};
            ::BareRuby::aot::NoMethodError_1* kept_23{};
            kept_23 = ::BareRuby::aot::kept_7;
            ::BareRuby::Object::show((kept_23 != nullptr ? ((left_24 = ::BareRuby::aot::code_3(kept_23)).present ? left_24.value : 0) : 0));
            ::BareRuby::exception_top = top_25;
          }
        }
        i_19 = ::BareRuby::Integer::plus(i_19, 1);
      }
    }
  } catch (...) {
    std::terminate();
  }
}
