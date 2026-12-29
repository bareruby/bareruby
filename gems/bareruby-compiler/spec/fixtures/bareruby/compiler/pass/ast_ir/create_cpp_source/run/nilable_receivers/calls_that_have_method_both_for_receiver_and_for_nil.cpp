#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> add_1(int32_t, ::BareRuby::Nilable<int32_t>);
int32_t add_2(int32_t, int32_t, int32_t);
int32_t add_3(int32_t, int32_t, int32_t);
int32_t level_4(int32_t);
int32_t add_5(::BareRuby::Nilable<int32_t>);
int32_t add_6(int32_t, int32_t);
int32_t add_7(int32_t, int32_t);
void level_8();
::BareRuby::Nilable<int32_t> pick_9(::BareRuby::aot::Object*, bool, int32_t);
::BareRuby::Nilable<int32_t> add_1(int32_t self_10, ::BareRuby::Nilable<int32_t> a_11) {
  int32_t k_12{};
  k_12 = 5;
  return a_11;
}
int32_t add_2(int32_t self_13, int32_t a_14, int32_t k_15) {
  return a_14;
}
int32_t add_3(int32_t self_16, int32_t a_17, int32_t k_18) {
  return a_17;
}
int32_t level_4(int32_t self_19) {
  return 2;
}
int32_t add_5(::BareRuby::Nilable<int32_t> a_20) {
  int32_t b_21{};
  int32_t k_22{};
  k_22 = 1;
  b_21 = 7;
  return k_22;
}
int32_t add_6(int32_t a_23, int32_t k_24) {
  int32_t b_25{};
  b_25 = 7;
  return k_24;
}
int32_t add_7(int32_t a_26, int32_t k_27) {
  int32_t b_28{};
  b_28 = 7;
  return k_27;
}
void level_8() {
}
::BareRuby::Nilable<int32_t> pick_9(::BareRuby::aot::Object* self_29, bool c_30, int32_t v_31) {
  if (c_30) {
    return ::BareRuby::Nilable<int32_t>{true, v_31};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_32{&main_object};
    ::BareRuby::Nilable<int32_t> x_33{};
    ::BareRuby::Nilable<int32_t> a_34{};
    int32_t b_35{};
    int32_t c_36{};
    int32_t d_37{};
    ::BareRuby::Nilable<int32_t> e_38{};
    ::BareRuby::Nilable<int32_t> f_39{};
    ::BareRuby::Nilable<int32_t> arg_40{};
    int32_t arg_41{};
    int32_t arg_42{};
    ::BareRuby::Nilable<int32_t> arg_43{};
    ::BareRuby::Nilable<int32_t> arg_44{};
    ::BareRuby::Nilable<int32_t> arg_45{};
    ::BareRuby::Nilable<int32_t> arg_46{};
    ::BareRuby::Nilable<int32_t> arg_47{};
    ::BareRuby::Nilable<int32_t> arg_48{};
    ::BareRuby::Nilable<int32_t> arg_49{};
    x_33 = ::BareRuby::aot::pick_9(self_32, true, 3);
    if (x_33.present) {
      a_34 = ::BareRuby::aot::add_1(x_33.value, ::BareRuby::Nilable<int32_t>{true, 1});
    } else {
      a_34 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::add_5(::BareRuby::Nilable<int32_t>{true, 1})};
    }
    arg_40 = x_33;
    arg_41 = (a_34.present ? 4 : 5);
    arg_42 = ((::BareRuby::aot::pick_9(self_32, true, 6)).present ? 7 : 8);
    if (arg_40.present) {
      b_35 = ::BareRuby::aot::add_2(arg_40.value, arg_41, arg_42);
    } else {
      b_35 = ::BareRuby::aot::add_6(arg_41, arg_42);
    }
    arg_43 = ::BareRuby::aot::pick_9(self_32, false, 3);
    ((::BareRuby::aot::pick_9(self_32, false, 2)).present ? 9 : 10);
    if (arg_43.present) {
      c_36 = ::BareRuby::aot::add_3(arg_43.value, 1, 11);
    } else {
      c_36 = ::BareRuby::aot::add_7(1, 11);
    }
    if (x_33.present) {
      ::BareRuby::aot::add_1(x_33.value, ::BareRuby::Nilable<int32_t>{true, 1});
    } else {
      ::BareRuby::aot::add_5(::BareRuby::Nilable<int32_t>{true, 1});
    }
    arg_44 = ::BareRuby::aot::pick_9(self_32, true, 3);
    if (arg_44.present) {
      ::BareRuby::aot::level_4(arg_44.value);
    } else {
      ::BareRuby::aot::level_8();
    }
    if (((arg_45 = ::BareRuby::aot::pick_9(self_32, true, 3), (arg_45.present ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::level_4(arg_45.value)} : (::BareRuby::aot::level_8(), ::BareRuby::Nilable<int32_t>{})))).present) {
      d_37 = 1;
    } else {
      d_37 = 2;
    }
    arg_46 = x_33;
    arg_47 = (x_33 = ::BareRuby::aot::pick_9(self_32, false, 4));
    if (arg_46.present) {
      e_38 = ::BareRuby::aot::add_1(arg_46.value, arg_47);
    } else {
      e_38 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::add_5(arg_47)};
    }
    arg_49 = (arg_48 = ::BareRuby::aot::pick_9(self_32, true, 2), (arg_48.present ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::level_4(arg_48.value)} : (::BareRuby::aot::level_8(), ::BareRuby::Nilable<int32_t>{})));
    if (arg_49.present) {
      f_39 = ::BareRuby::aot::add_1(arg_49.value, ::BareRuby::Nilable<int32_t>{true, 6});
    } else {
      f_39 = ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::add_5(::BareRuby::Nilable<int32_t>{true, 6})};
    }
  }
}
