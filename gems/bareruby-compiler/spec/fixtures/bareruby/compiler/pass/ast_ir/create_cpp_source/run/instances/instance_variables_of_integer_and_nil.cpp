#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
void tag_1(int32_t);
int32_t note_2();
void tag_1(int32_t self_3) {
}
int32_t note_2() {
  return 2;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_4{&main_object};
    int32_t b_5{};
    ::BareRuby::aot::tag_1(5);
    b_5 = ::BareRuby::aot::note_2();
  }
}
