#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Bus_1;
struct Object {};
struct Bus_1 {
  int32_t id{};
};
::BareRuby::aot::Bus_1* new_2(::BareRuby::aot::Bus_1*, int32_t);
::BareRuby::aot::Board::Pin* new_3(::BareRuby::aot::Board::Pin*, int32_t, ::BareRuby::aot::Bus_1*);
int32_t initialize_4(::BareRuby::aot::Bus_1*, int32_t);
void initialize_5(::BareRuby::aot::Board::Pin*, int32_t, ::BareRuby::aot::Bus_1*);
::BareRuby::Nilable<int32_t> level_6(::BareRuby::aot::Board::Pin*);
::BareRuby::aot::Board::Pin* maybe_7(::BareRuby::aot::Object*, ::BareRuby::aot::Board::Pin*, bool);
::BareRuby::aot::Bus_1* new_2(::BareRuby::aot::Bus_1* region_8, int32_t forwarded_9) {
  *region_8 = ::BareRuby::aot::Bus_1{};
  ::BareRuby::aot::initialize_4(region_8, forwarded_9);
  return region_8;
}
::BareRuby::aot::Board::Pin* new_3(::BareRuby::aot::Board::Pin* region_10, int32_t forwarded_11, ::BareRuby::aot::Bus_1* forwarded_12) {
  *region_10 = ::BareRuby::aot::Board::Pin{};
  ::BareRuby::aot::initialize_5(region_10, forwarded_11, forwarded_12);
  return region_10;
}
int32_t initialize_4(::BareRuby::aot::Bus_1* self_13, int32_t id_14) {
  return (self_13->id = id_14);
}
void initialize_5(::BareRuby::aot::Board::Pin* self_15, int32_t level_16, ::BareRuby::aot::Bus_1* bus_17) {
  self_15->level = ::BareRuby::Nilable<int32_t>{true, level_16};
  self_15->bus = bus_17;
}
::BareRuby::Nilable<int32_t> level_6(::BareRuby::aot::Board::Pin* self_18) {
  return self_18->level;
}
::BareRuby::aot::Board::Pin* maybe_7(::BareRuby::aot::Object* self_19, ::BareRuby::aot::Board::Pin* pin_20, bool c_21) {
  if (c_21) {
    return pin_20;
  } else {
    return nullptr;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_22{&main_object};
    ::BareRuby::aot::Board::Pin* pin_23{};
    ::BareRuby::Nilable<int32_t> arg_26{};
    ::BareRuby::aot::Bus_1 region_27{};
    ::BareRuby::aot::Board::Pin region_28{};
    ::BareRuby::aot::Board::Pin* arg_29{};
    ::BareRuby::aot::Board::Pin* arg_30{};
    ::BareRuby::aot::Board::Pin* arg_31{};
    ::BareRuby::aot::Board::Pin region_24{};
    ::BareRuby::aot::Bus_1 region_25{};
    pin_23 = ::BareRuby::aot::new_3(&region_24, 3, ::BareRuby::aot::new_2(&region_25, 1));
    ::BareRuby::Board::Pin::raise_level(pin_23, 4);
    (arg_26 = ::BareRuby::aot::level_6(pin_23), (arg_26.present ? static_cast<void>(::BareRuby::Object::show(arg_26.value)) : std::terminate()));
    ::BareRuby::Object::show((arg_29 = ::BareRuby::aot::new_3(&region_28, 5, ::BareRuby::aot::new_2(&region_27, 2)), ::BareRuby::Board::Pin::sum(pin_23, arg_29)));
    ::BareRuby::Object::show((arg_30 = ::BareRuby::aot::maybe_7(self_22, pin_23, true), (arg_30 != nullptr ? ::BareRuby::Board::Pin::sum(pin_23, arg_30) : ::BareRuby::Board::Pin::sum_nil(pin_23))));
    ::BareRuby::Object::show((arg_31 = ::BareRuby::aot::maybe_7(self_22, pin_23, false), (arg_31 != nullptr ? ::BareRuby::Board::Pin::sum(pin_23, arg_31) : ::BareRuby::Board::Pin::sum_nil(pin_23))));
  }
}
