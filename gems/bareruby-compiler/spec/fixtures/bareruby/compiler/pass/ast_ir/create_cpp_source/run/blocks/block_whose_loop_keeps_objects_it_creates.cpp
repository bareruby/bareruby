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
  ::BareRuby::aot::Object* self_9{};
};
void visit_references(Node_1& object) {
  ::BareRuby::moving::visit(object.rest);
}
::BareRuby::aot::Node_1* new_3(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
::BareRuby::Nilable<int32_t> value_4(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* rest_5(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* initialize_6(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
void again_7(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
void block_8(::BareRuby::aot::Environment_2*, int32_t);
::BareRuby::aot::Node_1* new_3(::BareRuby::aot::Node_1* region_10, int32_t forwarded_11, ::BareRuby::aot::Node_1* forwarded_12) {
  int32_t arg_13{};
  ::BareRuby::aot::Node_1* arg_14{};
  arg_13 = forwarded_11;
  arg_14 = forwarded_12;
  *region_10 = ::BareRuby::aot::Node_1{};
  ::BareRuby::aot::initialize_6(region_10, arg_13, arg_14);
  return region_10;
}
::BareRuby::Nilable<int32_t> value_4(::BareRuby::aot::Node_1* self_15) {
  return self_15->value;
}
::BareRuby::aot::Node_1* rest_5(::BareRuby::aot::Node_1* self_16) {
  return self_16->rest;
}
::BareRuby::aot::Node_1* initialize_6(::BareRuby::aot::Node_1* self_17, int32_t value_18, ::BareRuby::aot::Node_1* rest_19) {
  self_17->value = ::BareRuby::Nilable<int32_t>{true, value_18};
  return (self_17->rest = rest_19);
}
void again_7(::BareRuby::aot::Object* self_20, int32_t count_21, ::BareRuby::Proc block_22) {
  ::BareRuby::aot::block_8(static_cast<::BareRuby::aot::Environment_2*>(block_22.environment), count_21);
  if (::BareRuby::Integer::less(1, count_21)) {
    ::BareRuby::aot::again_7(self_20, ::BareRuby::Integer::plus(count_21, -1), block_22);
  }
}
void block_8(::BareRuby::aot::Environment_2* environment_23, int32_t count_24) {
  ::BareRuby::moving::Room region_32{};
  ::BareRuby::aot::Node_1* list_25{};
  int32_t index_26{};
  int32_t arg_28{};
  int32_t arg_29{};
  int32_t arg_30{};
  ::BareRuby::aot::Node_1* arg_31{};
  ::BareRuby::Nilable<int32_t> arg_33{};
  list_25 = nullptr;
  index_26 = 0;
  while (::BareRuby::Integer::less(index_26, 3)) {
    ::BareRuby::aot::Node_1 region_27{};
    list_25 = (arg_30 = (arg_28 = index_26, arg_29 = count_24, ::BareRuby::Integer::plus(arg_28, arg_29)), arg_31 = list_25, ::BareRuby::aot::new_3(&region_27, arg_30, arg_31));
    index_26 = ::BareRuby::Integer::plus(index_26, 1);
    ::BareRuby::moving::leave({region_32, &region_27}, list_25);
    if (region_32.small()) region_32.start = __builtin_alloca(region_32.grow());
    ::BareRuby::moving::receive(region_32, list_25);
  }
  while (list_25 != nullptr) {
    (arg_33 = ::BareRuby::aot::value_4(list_25), (arg_33.present ? static_cast<void>(::BareRuby::Kernel::show(arg_33.value)) : std::terminate()));
    list_25 = ::BareRuby::aot::rest_5(list_25);
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_34{&main_object};
    ::BareRuby::aot::Environment_2 region_35{};
    region_35 = ::BareRuby::aot::Environment_2{};
    region_35.self_9 = self_34;
    ::BareRuby::aot::again_7(self_34, 2, ::BareRuby::Proc{1, &region_35});
  }
}
