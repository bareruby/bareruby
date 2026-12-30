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
  ::BareRuby::aot::Object* self_9{};
};
void visit_references(Node_1& object) {
  ::BareRuby::moving::visit(object.rest);
}
::BareRuby::aot::Node_1* new_3(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
int32_t value_4(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* rest_5(::BareRuby::aot::Node_1*);
::BareRuby::aot::Node_1* initialize_6(::BareRuby::aot::Node_1*, int32_t, ::BareRuby::aot::Node_1*);
void again_7(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
void block_8(::BareRuby::aot::Environment_2*, int32_t);
::BareRuby::aot::Node_1* new_3(::BareRuby::aot::Node_1* region_10, int32_t forwarded_11, ::BareRuby::aot::Node_1* forwarded_12) {
  *region_10 = ::BareRuby::aot::Node_1{};
  ::BareRuby::aot::initialize_6(region_10, forwarded_11, forwarded_12);
  return region_10;
}
int32_t value_4(::BareRuby::aot::Node_1* self_13) {
  return self_13->value;
}
::BareRuby::aot::Node_1* rest_5(::BareRuby::aot::Node_1* self_14) {
  return self_14->rest;
}
::BareRuby::aot::Node_1* initialize_6(::BareRuby::aot::Node_1* self_15, int32_t value_16, ::BareRuby::aot::Node_1* rest_17) {
  self_15->value = value_16;
  return (self_15->rest = rest_17);
}
void again_7(::BareRuby::aot::Object* self_18, int32_t count_19, ::BareRuby::Proc block_20) {
  ::BareRuby::aot::block_8(static_cast<::BareRuby::aot::Environment_2*>(block_20.environment), count_19);
  if (::BareRuby::Integer::less(1, count_19)) {
    ::BareRuby::aot::again_7(self_18, ::BareRuby::Integer::plus(count_19, -1), block_20);
  }
}
void block_8(::BareRuby::aot::Environment_2* environment_21, int32_t count_22) {
  ::BareRuby::moving::Room region_27{};
  ::BareRuby::aot::Node_1* list_23{};
  int32_t index_24{};
  int32_t arg_26{};
  list_23 = nullptr;
  index_24 = 0;
  while (::BareRuby::Integer::less(index_24, 3)) {
    ::BareRuby::aot::Node_1 region_25{};
    list_23 = (arg_26 = ::BareRuby::Integer::plus(index_24, count_22), ::BareRuby::aot::new_3(&region_25, arg_26, list_23));
    index_24 = ::BareRuby::Integer::plus(index_24, 1);
    ::BareRuby::moving::leave({region_27, &region_25}, list_23);
    if (region_27.small()) region_27.start = __builtin_alloca(region_27.grow());
    ::BareRuby::moving::receive(region_27, list_23);
  }
  while (list_23 != nullptr) {
    ::BareRuby::Kernel::show(::BareRuby::aot::value_4(list_23));
    list_23 = ::BareRuby::aot::rest_5(list_23);
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_28{&main_object};
    ::BareRuby::aot::Environment_2 region_29{};
    region_29 = ::BareRuby::aot::Environment_2{};
    region_29.self_9 = self_28;
    ::BareRuby::aot::again_7(self_28, 2, ::BareRuby::Proc{1, &region_29});
  }
}
