#include <cstdint>
#include "nilable.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Node_1;
struct Object {};
struct Node_1 : ::BareRuby::moving::Movable {
  int32_t number{};
  ::BareRuby::aot::Node_1* following{};
};
void visit_references(Node_1& object) {
  ::BareRuby::moving::visit(object.following);
}
::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
int32_t number_3(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1* region_6, int32_t forwarded_7, ::BareRuby::aot::Node_1* forwarded_8) {
  *region_6 = ::BareRuby::aot::Node_1{};
  ::BareRuby::aot::initialize_5(region_6, forwarded_7, forwarded_8);
  return region_6;
}
int32_t number_3(::BareRuby::aot::Node_1* self_9) {
  return self_9->number;
}
::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1* self_10) {
  return self_10->following;
}
::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1* self_11, int32_t number_12, ::BareRuby::aot::Node_1* following_13) {
  self_11->number = number_12;
  return (self_11->following = following_13);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room region_19{};
    ::BareRuby::aot::Object* self_14{&main_object};
    ::BareRuby::aot::Node_1* head_15{};
    int32_t i_16{};
    int32_t sum_17{};
    int32_t arg_20{};
    head_15 = nullptr;
    i_16 = 0;
    while (::BareRuby::Integer::less(i_16, 5)) {
      ::BareRuby::aot::Node_1 region_18{};
      head_15 = ::BareRuby::aot::new_2(&region_18, i_16, head_15);
      i_16 = ::BareRuby::Integer::plus(i_16, 1);
      ::BareRuby::moving::leave({region_19, &region_18}, head_15);
      if (region_19.small()) region_19.start = __builtin_alloca(region_19.grow());
      ::BareRuby::moving::receive(region_19, head_15);
    }
    sum_17 = 0;
    while (head_15 != nullptr) {
      sum_17 = (arg_20 = ::BareRuby::aot::number_3(head_15), ::BareRuby::Integer::plus(sum_17, arg_20));
      head_15 = ::BareRuby::aot::following_4(head_15);
    }
    ::BareRuby::Object::show(sum_17);
  }
}
