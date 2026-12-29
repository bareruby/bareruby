#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Reading_1;
struct Object {};
struct Reading_1 {
  ::BareRuby::Nilable<int32_t> value{};
};
::BareRuby::aot::Reading_1* new_2(::BareRuby::aot::Reading_1*, int32_t);
::BareRuby::Nilable<int32_t> value_3(::BareRuby::aot::Reading_1*);
int32_t initialize_4(::BareRuby::aot::Reading_1*, int32_t);
int32_t at_5(::BareRuby::aot::Object*, int32_t);
::BareRuby::aot::Reading_1* new_2(::BareRuby::aot::Reading_1* region_6, int32_t forwarded_7) {
  *region_6 = ::BareRuby::aot::Reading_1{};
  ::BareRuby::aot::initialize_4(region_6, forwarded_7);
  return region_6;
}
::BareRuby::Nilable<int32_t> value_3(::BareRuby::aot::Reading_1* self_8) {
  return self_8->value;
}
int32_t initialize_4(::BareRuby::aot::Reading_1* self_9, int32_t value_10) {
  return (self_9->value = ::BareRuby::Nilable<int32_t>{true, value_10}).value;
}
int32_t at_5(::BareRuby::aot::Object* self_11, int32_t i_12) {
  if (::BareRuby::Integer::less(i_12, 2)) {
    return i_12;
  } else {
    return ::BareRuby::Integer::minus(11, i_12);
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_13{&main_object};
    int32_t i_14{};
    ::BareRuby::aot::Reading_1* max_15{};
    ::BareRuby::aot::Reading_1* reading_16{};
    int32_t arg_19{};
    std::size_t choice_20{};
    ::BareRuby::Nilable<int32_t> arg_21{};
    ::BareRuby::Nilable<int32_t> arg_22{};
    ::BareRuby::Nilable<int32_t> arg_23{};
    ::BareRuby::aot::Reading_1 region_17{};
    ::BareRuby::aot::Reading_1 region_18{};
    i_14 = 0;
    max_15 = nullptr;
    while (::BareRuby::Integer::less(i_14, 5)) {
      arg_19 = ::BareRuby::aot::at_5(self_13, i_14);
      choice_20 = ::BareRuby::moving::unused({{&region_17}, {&region_18}}, {max_15});
      reading_16 = ::BareRuby::aot::new_2(::BareRuby::moving::chosen({&region_17, &region_18}, choice_20), arg_19);
      if (max_15 != nullptr) {
        if ((arg_21 = ::BareRuby::aot::value_3(max_15), arg_22 = ::BareRuby::aot::value_3(reading_16), (arg_21.present ? static_cast<void>(0) : std::terminate()), (arg_22.present ? ::BareRuby::Integer::less(arg_21.value, arg_22.value) : (std::terminate(), bool{})))) {
          max_15 = reading_16;
        }
      } else {
        max_15 = reading_16;
      }
      i_14 = ::BareRuby::Integer::plus(i_14, 1);
    }
    if (max_15 != nullptr) {
      (arg_23 = ::BareRuby::aot::value_3(max_15), (arg_23.present ? static_cast<void>(::BareRuby::Object::show(arg_23.value)) : std::terminate()));
    }
  }
}
