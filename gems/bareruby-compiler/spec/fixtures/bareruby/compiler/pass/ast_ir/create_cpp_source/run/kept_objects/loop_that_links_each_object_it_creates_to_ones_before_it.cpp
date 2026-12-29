#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Node_1;
struct Object {};
struct Node_1 : ::BareRuby::moving::Movable {
  ::BareRuby::Nilable<int32_t> number{};
  ::BareRuby::aot::Node_1* following{};
};
void visit_references(Node_1& object) {
  ::BareRuby::moving::visit(object.following);
}
::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1* region_6, int32_t forwarded_7, ::BareRuby::aot::Node_1* forwarded_8) {
  int32_t arg_9{};
  ::BareRuby::aot::Node_1* arg_10{};
  arg_9 = forwarded_7;
  arg_10 = forwarded_8;
  *region_6 = ::BareRuby::aot::Node_1{};
  ::BareRuby::aot::initialize_5(region_6, arg_9, arg_10);
  return region_6;
}
::BareRuby::Nilable<int32_t> number_3(::BareRuby::aot::Node_1* self_11) {
  return self_11->number;
}
::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1* self_12) {
  return self_12->following;
}
::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1* self_13, int32_t number_14, ::BareRuby::aot::Node_1* following_15) {
  self_13->number = ::BareRuby::Nilable<int32_t>{true, number_14};
  return (self_13->following = following_15);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room region_23{};
    ::BareRuby::aot::Object* self_16{&main_object};
    ::BareRuby::aot::Node_1* head_17{};
    int32_t i_18{};
    int32_t sum_19{};
    int32_t arg_21{};
    ::BareRuby::aot::Node_1* arg_22{};
    int32_t arg_24{};
    ::BareRuby::Nilable<int32_t> arg_25{};
    head_17 = nullptr;
    i_18 = 0;
    while (::BareRuby::Integer::less(i_18, 5)) {
      ::BareRuby::aot::Node_1 region_20{};
      head_17 = (arg_21 = i_18, arg_22 = head_17, ::BareRuby::aot::new_2(&region_20, arg_21, arg_22));
      i_18 = ::BareRuby::Integer::plus(i_18, 1);
      ::BareRuby::moving::leave({region_23, &region_20}, head_17);
      if (region_23.small()) region_23.start = __builtin_alloca(region_23.grow());
      ::BareRuby::moving::receive(region_23, head_17);
    }
    sum_19 = 0;
    while (head_17 != nullptr) {
      sum_19 = (arg_24 = sum_19, arg_25 = ::BareRuby::aot::number_3(head_17), (arg_25.present ? ::BareRuby::Integer::plus(arg_24, arg_25.value) : (std::terminate(), int32_t{})));
      head_17 = ::BareRuby::aot::following_4(head_17);
    }
    ::BareRuby::Object::show(sum_19);
  }
}
