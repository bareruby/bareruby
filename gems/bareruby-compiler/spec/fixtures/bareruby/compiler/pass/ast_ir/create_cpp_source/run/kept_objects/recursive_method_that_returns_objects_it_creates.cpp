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
::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1*, int32_t);
int32_t number_3(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* following_set_5(::BareRuby::aot::Node_1*, ::BareRuby::aot::Node_1*);
void initialize_6(::BareRuby::aot::Node_1*, int32_t);
::BareRuby::aot::Node_1* build_7(::BareRuby::aot::Object*, int32_t);
int32_t total_8(::BareRuby::aot::Object*, ::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1* region_9, int32_t forwarded_10) {
  *region_9 = ::BareRuby::aot::Node_1{};
  ::BareRuby::aot::initialize_6(region_9, forwarded_10);
  return region_9;
}
int32_t number_3(::BareRuby::aot::Node_1* self_11) {
  return self_11->number;
}
::BareRuby::aot::Node_1* following_4(::BareRuby::aot::Node_1* self_12) {
  return self_12->following;
}
::BareRuby::aot::Node_1* following_set_5(::BareRuby::aot::Node_1* self_13, ::BareRuby::aot::Node_1* forwarded_14) {
  return ((::BareRuby::moving::hold(self_13), self_13->following = forwarded_14));
}
void initialize_6(::BareRuby::aot::Node_1* self_15, int32_t number_16) {
  self_15->number = number_16;
  self_15->following = nullptr;
}
::BareRuby::aot::Node_1* build_7(::BareRuby::aot::Object* self_17, int32_t count_18) {
  ::BareRuby::moving::Room region_23{};
  ::BareRuby::aot::Node_1* node_19{};
  ::BareRuby::aot::Node_1* value_20{};
  ::BareRuby::aot::Node_1 region_21{};
  ::BareRuby::aot::Node_1* value_22{};
  ::BareRuby::aot::Node_1* arg_24{};
  ::BareRuby::aot::Node_1* received_25{};
  ::BareRuby::moving::Frame frame_26{&region_21, &region_23};
  if (::BareRuby::Integer::same(count_18, 0)) {
    value_22 = nullptr;
    ::BareRuby::moving::leave({&region_21, region_23}, value_22);
    return value_22;
  }
  node_19 = ::BareRuby::aot::new_2(&region_21, count_18);
  received_25 = ::BareRuby::aot::build_7(self_17, ::BareRuby::Integer::minus(count_18, 1));
  if (region_23.small()) region_23.start = __builtin_alloca(region_23.grow());
  ::BareRuby::moving::receive(region_23, received_25);
  arg_24 = received_25;
  ::BareRuby::aot::following_set_5(node_19, arg_24);
  value_20 = node_19;
  ::BareRuby::moving::leave({&region_21, region_23}, value_20);
  return value_20;
}
int32_t total_8(::BareRuby::aot::Object* self_27, ::BareRuby::aot::Node_1* node_28) {
  int32_t sum_29{};
  int32_t arg_30{};
  sum_29 = 0;
  while (node_28 != nullptr) {
    sum_29 = (arg_30 = ::BareRuby::aot::number_3(node_28), ::BareRuby::Integer::plus(sum_29, arg_30));
    node_28 = ::BareRuby::aot::following_4(node_28);
  }
  return sum_29;
}
}
namespace BareRuby::moving {
void drop_holders() { drop<::BareRuby::aot::Node_1>(); }
void detach_holders() { detach<::BareRuby::aot::Node_1>(); }
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room region_35{};
    ::BareRuby::aot::Object* self_31{&main_object};
    int32_t arg_32{};
    ::BareRuby::aot::Node_1* arg_33{};
    ::BareRuby::aot::Node_1* received_34{};
    received_34 = ::BareRuby::aot::build_7(self_31, 4);
    if (region_35.small()) region_35.start = __builtin_alloca(region_35.grow());
    ::BareRuby::moving::receive(region_35, received_34);
    arg_33 = received_34;
    arg_32 = ::BareRuby::aot::total_8(self_31, arg_33);
    ::BareRuby::Object::show(arg_32);
  }
}
