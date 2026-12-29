#include <cstdint>
#include <exception>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t twice_1(int32_t);
bool flag_2(int32_t);
int32_t add_3(int32_t);
int32_t size_4();
::BareRuby::Nilable<int32_t> pick_5(::BareRuby::aot::Object*, bool, int32_t);
bool pick_6(::BareRuby::aot::Object*, bool);
bool flagged_7(::BareRuby::aot::Object*, bool);
int32_t twice_1(int32_t self_8) {
  return 6;
}
bool flag_2(int32_t self_9) {
  return true;
}
int32_t add_3(int32_t a_10) {
  return a_10;
}
int32_t size_4() {
  return 5;
}
::BareRuby::Nilable<int32_t> pick_5(::BareRuby::aot::Object* self_11, bool c_12, int32_t v_13) {
  if (c_12) {
    return ::BareRuby::Nilable<int32_t>{true, v_13};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
bool pick_6(::BareRuby::aot::Object* self_14, bool c_15) {
  if (c_15) {
    return true;
  } else {
    return false;
  }
}
bool flagged_7(::BareRuby::aot::Object* self_16, bool c_17) {
  ::BareRuby::Nilable<int32_t> arg_18{};
  return (arg_18 = ::BareRuby::aot::pick_5(self_16, c_17, 3), (arg_18.present ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::flag_2(arg_18.value));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_19{&main_object};
    int32_t a_20{};
    int32_t b_21{};
    ::BareRuby::Nilable<int32_t> x_22{};
    int32_t c_23{};
    bool d_24{};
    ::BareRuby::Nilable<int32_t> arg_25{};
    ::BareRuby::Nilable<int32_t> arg_26{};
    ::BareRuby::Nilable<int32_t> arg_27{};
    bool arg_28{};
    a_20 = (arg_25 = ::BareRuby::aot::pick_5(self_19, true, 3), (arg_25.present ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::twice_1(arg_25.value));
    b_21 = (arg_26 = ::BareRuby::aot::pick_5(self_19, false, 3), (!(arg_26.present) ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::add_3(4));
    x_22 = ::BareRuby::aot::pick_5(self_19, true, 7);
    (arg_27 = x_22, (arg_27.present ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::twice_1(arg_27.value));
    c_23 = (arg_28 = ::BareRuby::aot::pick_6(self_19, true), (arg_28 ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::size_4());
    d_24 = ::BareRuby::aot::flagged_7(self_19, true);
  }
}
