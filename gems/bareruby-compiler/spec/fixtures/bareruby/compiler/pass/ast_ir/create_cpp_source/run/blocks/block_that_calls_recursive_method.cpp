#include <cstdint>
#include "nilable.hpp"
#include "proc.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Node_1;
struct Environment_2;
struct Object {};
struct Node_1 : ::BareRuby::moving::Movable {
  int32_t value{};
  ::BareRuby::aot::Node_1* rest{};
};
struct Environment_2 {
  ::BareRuby::aot::Object* self_10{};
};
void visit_references(Node_1& object) {
  ::BareRuby::moving::visit(object.rest);
}
::BareRuby::aot::Node_1* new_3(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
int32_t value_4(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* rest_5(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* initialize_6(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* build_7(::BareRuby::aot::Object*, int32_t);
void again_8(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
void block_9(::BareRuby::aot::Environment_2*, int32_t);
::BareRuby::aot::Node_1* new_3(::BareRuby::aot::Node_1* region_11, int32_t forwarded_12, ::BareRuby::aot::Node_1* forwarded_13) {
  *region_11 = ::BareRuby::aot::Node_1{};
  ::BareRuby::aot::initialize_6(region_11, forwarded_12, forwarded_13);
  return region_11;
}
int32_t value_4(::BareRuby::aot::Node_1* self_14) {
  return self_14->value;
}
::BareRuby::aot::Node_1* rest_5(::BareRuby::aot::Node_1* self_15) {
  return self_15->rest;
}
::BareRuby::aot::Node_1* initialize_6(::BareRuby::aot::Node_1* self_16, int32_t value_17, ::BareRuby::aot::Node_1* rest_18) {
  self_16->value = value_17;
  return ((::BareRuby::moving::hold(self_16), self_16->rest = rest_18));
}
::BareRuby::aot::Node_1* build_7(::BareRuby::aot::Object* self_19, int32_t count_20) {
  ::BareRuby::moving::Room region_24{};
  ::BareRuby::aot::Node_1* value_21{};
  ::BareRuby::aot::Node_1 region_22{};
  ::BareRuby::aot::Node_1* value_23{};
  ::BareRuby::aot::Node_1* arg_25{};
  ::BareRuby::aot::Node_1* received_26{};
  ::BareRuby::moving::Frame frame_27{&region_22, &region_24};
  if (::BareRuby::Integer::less(0, count_20)) {
  } else {
    value_23 = nullptr;
    ::BareRuby::moving::leave({&region_22, region_24}, value_23);
    return value_23;
  }
  received_26 = ::BareRuby::aot::build_7(self_19, ::BareRuby::Integer::plus(count_20, -1));
  if (region_24.small()) region_24.start = __builtin_alloca(region_24.grow());
  ::BareRuby::moving::receive(region_24, received_26);
  arg_25 = received_26;
  value_21 = ::BareRuby::aot::new_3(&region_22, count_20, arg_25);
  ::BareRuby::moving::leave({&region_22, region_24}, value_21);
  return value_21;
}
void again_8(::BareRuby::aot::Object* self_28, int32_t count_29, ::BareRuby::Proc block_30) {
  ::BareRuby::aot::block_9(static_cast<::BareRuby::aot::Environment_2*>(block_30.environment), count_29);
  if (::BareRuby::Integer::less(1, count_29)) {
    ::BareRuby::aot::again_8(self_28, ::BareRuby::Integer::plus(count_29, -1), block_30);
  }
}
void block_9(::BareRuby::aot::Environment_2* environment_31, int32_t count_32) {
  ::BareRuby::moving::Room region_35{};
  ::BareRuby::aot::Node_1* list_33{};
  ::BareRuby::aot::Node_1* received_34{};
  ::BareRuby::moving::Frame frame_36{&region_35};
  received_34 = ::BareRuby::aot::build_7(environment_31->self_10, count_32);
  if (region_35.small()) region_35.start = __builtin_alloca(region_35.grow());
  ::BareRuby::moving::receive(region_35, received_34);
  list_33 = received_34;
  while (list_33 != nullptr) {
    ::BareRuby::Kernel::show(::BareRuby::aot::value_4(list_33));
    list_33 = ::BareRuby::aot::rest_5(list_33);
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
    ::BareRuby::aot::Object* self_37{&main_object};
    ::BareRuby::aot::Environment_2 region_38{};
    region_38 = ::BareRuby::aot::Environment_2{};
    region_38.self_10 = self_37;
    ::BareRuby::aot::again_8(self_37, 3, ::BareRuby::Proc{1, &region_38});
  }
}
