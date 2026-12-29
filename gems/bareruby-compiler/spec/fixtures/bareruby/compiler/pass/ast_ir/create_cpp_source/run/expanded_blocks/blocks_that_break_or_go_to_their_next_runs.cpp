#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
bool flag_1(::BareRuby::aot::Object*, bool);
int32_t skip_2(::BareRuby::aot::Object*, bool);
::BareRuby::Nilable<int32_t> stop_3(::BareRuby::aot::Object*, bool);
::BareRuby::Nilable<int32_t> direct_4(::BareRuby::aot::Object*, bool);
int32_t leave_5(::BareRuby::aot::Object*, bool);
void ended_6(::BareRuby::aot::Object*, bool);
bool flag_1(::BareRuby::aot::Object* self_7, bool b_8) {
  return b_8;
}
int32_t skip_2(::BareRuby::aot::Object* self_9, bool c_10) {
  int32_t x_11{};
  ::BareRuby::aot::Object* self_12{};
  int32_t n_13{};
  int32_t n_14{};
  ::BareRuby::aot::Object* self_15{};
  {
    self_12 = self_9;
    {
      n_13 = 1;
      if (c_10) {
        ::BareRuby::aot::flag_1(self_9, c_10);
        goto end_1;
      }
      ::BareRuby::aot::flag_1(self_9, false);
    }
    end_1:;
    {
      n_14 = 2;
      if (c_10) {
        ::BareRuby::aot::flag_1(self_9, c_10);
        goto end_2;
      }
      ::BareRuby::aot::flag_1(self_9, false);
    }
    end_2:;
  }
  {
    self_15 = self_9;
    {
      if (c_10) {
        x_11 = 3;
        goto end_3;
      }
      x_11 = 4;
    }
    end_3:;
  }
  return x_11;
}
::BareRuby::Nilable<int32_t> stop_3(::BareRuby::aot::Object* self_16, bool c_17) {
  ::BareRuby::Nilable<int32_t> y_18{};
  ::BareRuby::aot::Object* self_19{};
  ::BareRuby::aot::Object* self_20{};
  {
    self_19 = self_16;
    while (true) {
      {
        if (::BareRuby::aot::flag_1(self_16, c_17)) {
          goto end_4;
        } else {
          c_17 = true;
        }
      }
    }
  }
  end_4:;
  {
    self_20 = self_16;
    while (true) {
      if (!(true)) {
        y_18 = ::BareRuby::Nilable<int32_t>{};
        break;
      }
      {
        if (c_17) {
          y_18 = ::BareRuby::Nilable<int32_t>{true, 7};
          goto end_5;
        }
        c_17 = ::BareRuby::aot::flag_1(self_16, true);
      }
    }
  }
  end_5:;
  return y_18;
}
::BareRuby::Nilable<int32_t> direct_4(::BareRuby::aot::Object* self_21, bool c_22) {
  ::BareRuby::aot::Object* self_23{};
  {
    self_23 = self_21;
    while (true) {
      if (!(true)) {
        return ::BareRuby::Nilable<int32_t>{};
      }
      {
        if (c_22) {
          return ::BareRuby::Nilable<int32_t>{true, 1};
        }
        c_22 = true;
      }
    }
  }
}
int32_t leave_5(::BareRuby::aot::Object* self_24, bool c_25) {
  ::BareRuby::aot::Object* self_26{};
  {
    self_26 = self_24;
    while (true) {
      {
        if (c_25) {
          return 2;
        }
        c_25 = true;
      }
    }
  }
  return 3;
}
void ended_6(::BareRuby::aot::Object* self_27, bool c_28) {
  ::BareRuby::aot::Object* self_29{};
  {
    self_29 = self_27;
    {
      if (c_28) {
        goto end_6;
      }
      ::BareRuby::aot::flag_1(self_27, c_28);
    }
    end_6:;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_30{&main_object};
    ::BareRuby::aot::skip_2(self_30, true);
    ::BareRuby::aot::stop_3(self_30, false);
    ::BareRuby::aot::direct_4(self_30, false);
    ::BareRuby::aot::leave_5(self_30, false);
    ::BareRuby::aot::ended_6(self_30, true);
  }
}
