#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "proc.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Node_1;
struct Environment_2;
struct Object {};
struct Node_1 : ::BareRuby::moving::Movable {
  ::BareRuby::Nilable<int32_t> value{};
  ::BareRuby::aot::Node_1* rest{};
};
struct Environment_2 {
  ::BareRuby::aot::Object* self_10{};
};
void visit_references(Node_1& object) {
  ::BareRuby::moving::visit(object.rest);
}
::BareRuby::aot::Node_1* new_3(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
::BareRuby::Nilable<int32_t> value_4(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* rest_5(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* initialize_6(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* build_7(::BareRuby::aot::Object*, int32_t);
void again_8(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
void block_9(::BareRuby::aot::Environment_2*, int32_t);
::BareRuby::aot::Node_1* new_3(::BareRuby::aot::Node_1* region_11, int32_t forwarded_12, ::BareRuby::aot::Node_1* forwarded_13) {
  int32_t arg_14{};
  ::BareRuby::aot::Node_1* arg_15{};
  arg_14 = forwarded_12;
  arg_15 = forwarded_13;
  *region_11 = ::BareRuby::aot::Node_1{};
  ::BareRuby::aot::initialize_6(region_11, arg_14, arg_15);
  return region_11;
}
::BareRuby::Nilable<int32_t> value_4(::BareRuby::aot::Node_1* self_16) {
  return self_16->value;
}
::BareRuby::aot::Node_1* rest_5(::BareRuby::aot::Node_1* self_17) {
  return self_17->rest;
}
::BareRuby::aot::Node_1* initialize_6(::BareRuby::aot::Node_1* self_18, int32_t value_19, ::BareRuby::aot::Node_1* rest_20) {
  self_18->value = ::BareRuby::Nilable<int32_t>{true, value_19};
  return ((::BareRuby::moving::hold(self_18), self_18->rest = rest_20));
}
::BareRuby::aot::Node_1* build_7(::BareRuby::aot::Object* self_21, int32_t count_22) {
  ::BareRuby::moving::Room region_26{};
  ::BareRuby::aot::Node_1* value_23{};
  ::BareRuby::aot::Node_1 region_24{};
  ::BareRuby::aot::Node_1* value_25{};
  int32_t arg_27{};
  ::BareRuby::aot::Node_1* arg_28{};
  ::BareRuby::aot::Node_1* received_29{};
  ::BareRuby::moving::Frame frame_30{{&region_24}, {&region_26}};
  if (::BareRuby::Integer::less(0, count_22)) {
  } else {
    value_25 = nullptr;
    ::BareRuby::moving::leave({&region_24, region_26}, value_25);
    return value_25;
  }
  arg_27 = count_22;
  received_29 = ::BareRuby::aot::build_7(self_21, ::BareRuby::Integer::plus(count_22, -1));
  if (region_26.small()) region_26.start = __builtin_alloca(region_26.grow());
  ::BareRuby::moving::receive(region_26, received_29);
  arg_28 = received_29;
  value_23 = ::BareRuby::aot::new_3(&region_24, arg_27, arg_28);
  ::BareRuby::moving::leave({&region_24, region_26}, value_23);
  return value_23;
}
void again_8(::BareRuby::aot::Object* self_31, int32_t count_32, ::BareRuby::Proc block_33) {
  ::BareRuby::aot::block_9(static_cast<::BareRuby::aot::Environment_2*>(block_33.environment), count_32);
  if (::BareRuby::Integer::less(1, count_32)) {
    ::BareRuby::aot::again_8(self_31, ::BareRuby::Integer::plus(count_32, -1), block_33);
  }
}
void block_9(::BareRuby::aot::Environment_2* environment_34, int32_t count_35) {
  ::BareRuby::moving::Room region_38{};
  ::BareRuby::aot::Node_1* list_36{};
  ::BareRuby::aot::Node_1* received_37{};
  ::BareRuby::Nilable<int32_t> arg_39{};
  ::BareRuby::moving::Frame frame_40{{}, {&region_38}};
  received_37 = ::BareRuby::aot::build_7(environment_34->self_10, count_35);
  if (region_38.small()) region_38.start = __builtin_alloca(region_38.grow());
  ::BareRuby::moving::receive(region_38, received_37);
  list_36 = received_37;
  while (list_36 != nullptr) {
    (arg_39 = ::BareRuby::aot::value_4(list_36), (arg_39.present ? static_cast<void>(::BareRuby::Kernel::show(arg_39.value)) : std::terminate()));
    list_36 = ::BareRuby::aot::rest_5(list_36);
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
    ::BareRuby::aot::Object* self_41{&main_object};
    ::BareRuby::aot::Environment_2 region_42{};
    region_42 = ::BareRuby::aot::Environment_2{};
    region_42.self_10 = self_41;
    ::BareRuby::aot::again_8(self_41, 3, ::BareRuby::Proc{1, &region_42});
  }
}
