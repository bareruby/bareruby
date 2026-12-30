#include <cstdint>
#include "nilable.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Node_1;
struct Object {};
struct Node_1 : ::BareRuby::moving::Movable {
  int32_t value{};
  ::BareRuby::aot::Node_1* rest{};
};
void visit_references(Node_1& object) {
  ::BareRuby::moving::visit(object.rest);
}
::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
int32_t value_3(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* rest_4(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* build_6(::BareRuby::aot::Object*, int32_t);
::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1* region_7, int32_t forwarded_8, ::BareRuby::aot::Node_1* forwarded_9) {
  *region_7 = ::BareRuby::aot::Node_1{};
  ::BareRuby::aot::initialize_5(region_7, forwarded_8, forwarded_9);
  return region_7;
}
int32_t value_3(::BareRuby::aot::Node_1* self_10) {
  return self_10->value;
}
::BareRuby::aot::Node_1* rest_4(::BareRuby::aot::Node_1* self_11) {
  return self_11->rest;
}
::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1* self_12, int32_t value_13, ::BareRuby::aot::Node_1* rest_14) {
  self_12->value = value_13;
  return ((::BareRuby::moving::hold(self_12), self_12->rest = rest_14));
}
::BareRuby::aot::Node_1* build_6(::BareRuby::aot::Object* self_15, int32_t count_16) {
  ::BareRuby::moving::Room region_23{};
  ::BareRuby::aot::Node_1 region_17{};
  ::BareRuby::aot::Node_1* value_18{};
  ::BareRuby::aot::Node_1* value_20{};
  ::BareRuby::aot::Node_1* arg_21{};
  ::BareRuby::aot::Node_1* received_22{};
  ::BareRuby::moving::Frame frame_25{&region_17, &region_23};
  {
    {
      if (::BareRuby::Integer::less(count_16, 1)) {
        value_18 = nullptr;
        goto leave_19;
      }
      received_22 = ::BareRuby::aot::build_6(self_15, ::BareRuby::Integer::plus(count_16, -1));
      if (region_23.small()) region_23.start = __builtin_alloca(region_23.grow());
      ::BareRuby::moving::receive(region_23, received_22);
      arg_21 = received_22;
      value_20 = ::BareRuby::aot::new_2(&region_17, count_16, arg_21);
      goto leave_24;
    }
    leave_19: {
      ::BareRuby::Object::show(::BareRuby::Integer::plus(count_16, 10));
      ::BareRuby::moving::leave({&region_17, region_23}, value_18);
      return value_18;
    }
    leave_24: {
      ::BareRuby::Object::show(::BareRuby::Integer::plus(count_16, 10));
      ::BareRuby::moving::leave({&region_17, region_23}, value_20);
      return value_20;
    }
  }
}
}
namespace BareRuby::moving {
void drop_holders() { drop<::BareRuby::aot::Node_1>(); }
void detach_holders() { detach<::BareRuby::aot::Node_1>(); }
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room region_29{};
    ::BareRuby::aot::Object* self_26{&main_object};
    ::BareRuby::aot::Node_1* list_27{};
    ::BareRuby::aot::Node_1* received_28{};
    received_28 = ::BareRuby::aot::build_6(self_26, 3);
    if (region_29.small()) region_29.start = __builtin_alloca(region_29.grow());
    ::BareRuby::moving::receive(region_29, received_28);
    list_27 = received_28;
    while (list_27 != nullptr) {
      ::BareRuby::Object::show(::BareRuby::aot::value_3(list_27));
      list_27 = ::BareRuby::aot::rest_4(list_27);
    }
  }
}
