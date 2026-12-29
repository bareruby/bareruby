#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Node_1;
struct Object {};
struct Node_1 : ::BareRuby::moving::Movable {
  ::BareRuby::Nilable<int32_t> value{};
  ::BareRuby::aot::Node_1* rest{};
};
void visit_references(Node_1& object) {
  ::BareRuby::moving::visit(object.rest);
}
::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
::BareRuby::Nilable<int32_t> value_3(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* rest_4(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* build_6(::BareRuby::aot::Object*, int32_t);
::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1* region_7, int32_t forwarded_8, ::BareRuby::aot::Node_1* forwarded_9) {
  int32_t arg_10{};
  ::BareRuby::aot::Node_1* arg_11{};
  arg_10 = forwarded_8;
  arg_11 = forwarded_9;
  *region_7 = ::BareRuby::aot::Node_1{};
  ::BareRuby::aot::initialize_5(region_7, arg_10, arg_11);
  return region_7;
}
::BareRuby::Nilable<int32_t> value_3(::BareRuby::aot::Node_1* self_12) {
  return self_12->value;
}
::BareRuby::aot::Node_1* rest_4(::BareRuby::aot::Node_1* self_13) {
  return self_13->rest;
}
::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1* self_14, int32_t value_15, ::BareRuby::aot::Node_1* rest_16) {
  self_14->value = ::BareRuby::Nilable<int32_t>{true, value_15};
  return ((::BareRuby::moving::hold(self_14), self_14->rest = rest_16));
}
::BareRuby::aot::Node_1* build_6(::BareRuby::aot::Object* self_17, int32_t count_18) {
  ::BareRuby::moving::Room region_26{};
  ::BareRuby::aot::Node_1 region_19{};
  ::BareRuby::aot::Node_1* value_20{};
  ::BareRuby::aot::Node_1* value_22{};
  int32_t arg_23{};
  ::BareRuby::aot::Node_1* arg_24{};
  ::BareRuby::aot::Node_1* received_25{};
  ::BareRuby::moving::Frame frame_28{{&region_19}, {&region_26}};
  {
    {
      if (::BareRuby::Integer::less(count_18, 1)) {
        value_20 = nullptr;
        goto leave_21;
      }
      arg_23 = count_18;
      received_25 = ::BareRuby::aot::build_6(self_17, ::BareRuby::Integer::plus(count_18, -1));
      if (region_26.small()) region_26.start = __builtin_alloca(region_26.grow());
      ::BareRuby::moving::receive(region_26, received_25);
      arg_24 = received_25;
      value_22 = ::BareRuby::aot::new_2(&region_19, arg_23, arg_24);
      goto leave_27;
    }
    leave_21: {
      ::BareRuby::Object::show(::BareRuby::Integer::plus(count_18, 10));
      ::BareRuby::moving::leave({&region_19, region_26}, value_20);
      return value_20;
    }
    leave_27: {
      ::BareRuby::Object::show(::BareRuby::Integer::plus(count_18, 10));
      ::BareRuby::moving::leave({&region_19, region_26}, value_22);
      return value_22;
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
    ::BareRuby::moving::Room region_32{};
    ::BareRuby::aot::Object* self_29{&main_object};
    ::BareRuby::aot::Node_1* list_30{};
    ::BareRuby::aot::Node_1* received_31{};
    ::BareRuby::Nilable<int32_t> arg_33{};
    received_31 = ::BareRuby::aot::build_6(self_29, 3);
    if (region_32.small()) region_32.start = __builtin_alloca(region_32.grow());
    ::BareRuby::moving::receive(region_32, received_31);
    list_30 = received_31;
    while (list_30 != nullptr) {
      (arg_33 = ::BareRuby::aot::value_3(list_30), (arg_33.present ? static_cast<void>(::BareRuby::Object::show(arg_33.value)) : std::terminate()));
      list_30 = ::BareRuby::aot::rest_4(list_30);
    }
  }
}
