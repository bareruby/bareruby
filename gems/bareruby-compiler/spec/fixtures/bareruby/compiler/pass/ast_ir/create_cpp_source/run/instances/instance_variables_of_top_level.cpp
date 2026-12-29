#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {
  ::BareRuby::Nilable<int32_t> count{};
  uint8_t switch_{2};
  ::BareRuby::Nilable<float> switch__{};
  bool kind{};
  ::BareRuby::Nilable<float> rate{};
};
int32_t bump_1(::BareRuby::aot::Object*, int32_t);
::BareRuby::Nilable<int32_t> count_2(::BareRuby::aot::Object*);
int32_t add_3(::BareRuby::aot::Object*, ::BareRuby::Nilable<int32_t>, int32_t);
int32_t bump_1(::BareRuby::aot::Object* self_4, int32_t n_5) {
  return (self_4->count = ::BareRuby::Nilable<int32_t>{true, n_5}).value;
}
::BareRuby::Nilable<int32_t> count_2(::BareRuby::aot::Object* self_6) {
  return self_6->count;
}
int32_t add_3(::BareRuby::aot::Object* self_7, ::BareRuby::Nilable<int32_t> a_8, int32_t b_9) {
  return b_9;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_10{&main_object};
    ::BareRuby::Nilable<int32_t> a_11{};
    int32_t b_12{};
    float c_13{};
    int32_t e_14{};
    bool f_15{};
    int32_t g_16{};
    ::BareRuby::Nilable<int32_t> arg_17{};
    int32_t arg_18{};
    self_10->count = ::BareRuby::Nilable<int32_t>{true, 1};
    self_10->switch_ = static_cast<uint8_t>(true);
    self_10->switch__ = ::BareRuby::Nilable<float>{true, 2.5f};
    self_10->kind = true;
    a_11 = ::BareRuby::aot::count_2(self_10);
    b_12 = ::BareRuby::aot::bump_1(self_10, 4);
    c_13 = (self_10->rate = ::BareRuby::Nilable<float>{true, 2.5f}).value;
    if (self_10->switch_ == 1) {
      e_14 = 1;
    } else {
      e_14 = 2;
    }
    if (self_10->kind) {
      f_15 = true;
    } else {
      f_15 = false;
    }
    g_16 = (arg_17 = self_10->count, arg_18 = ::BareRuby::aot::bump_1(self_10, 5), ::BareRuby::aot::add_3(self_10, arg_17, arg_18));
  }
}
