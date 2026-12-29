#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
float pick_1(::BareRuby::aot::Object*, int32_t, float);
::BareRuby::aot::Object* me_2(::BareRuby::aot::Object*);
void none_3(::BareRuby::aot::Object*);
bool keep_4(::BareRuby::aot::Object*, bool);
float pick_1(::BareRuby::aot::Object* self_5, int32_t a_6, float b_7) {
  return b_7;
}
::BareRuby::aot::Object* me_2(::BareRuby::aot::Object* self_8) {
  return self_8;
}
void none_3(::BareRuby::aot::Object* self_9) {
}
bool keep_4(::BareRuby::aot::Object* self_10, bool a_11) {
  bool b_12{};
  b_12 = a_11;
  return b_12;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_13{&main_object};
    float x_14{};
    ::BareRuby::aot::Object* y_15{};
    bool z_16{};
    x_14 = ::BareRuby::aot::pick_1(self_13, 1, 2.5f);
    y_15 = ::BareRuby::aot::me_2(self_13);
    ::BareRuby::aot::none_3(self_13);
    z_16 = ::BareRuby::aot::keep_4(self_13, true);
  }
}
