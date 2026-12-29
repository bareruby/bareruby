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
::BareRuby::aot::Node_1* new_2(::BareRuby::aot::Node_1* region_6, int32_t forwarded_7, ::BareRuby::aot::Node_1* forwarded_8) {
  int32_t arg_9{};
  ::BareRuby::aot::Node_1* arg_10{};
  arg_9 = forwarded_7;
  arg_10 = forwarded_8;
  *region_6 = ::BareRuby::aot::Node_1{};
  ::BareRuby::aot::initialize_5(region_6, arg_9, arg_10);
  return region_6;
}
int32_t value_3(::BareRuby::aot::Node_1* self_11) {
  return self_11->value;
}
::BareRuby::aot::Node_1* rest_4(::BareRuby::aot::Node_1* self_12) {
  return self_12->rest;
}
::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1* self_13, int32_t value_14, ::BareRuby::aot::Node_1* rest_15) {
  self_13->value = value_14;
  return (self_13->rest = rest_15);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room region_24{};
    ::BareRuby::aot::Object* self_16{&main_object};
    ::BareRuby::aot::Node_1* list_17{};
    int32_t index_18{};
    int32_t arg_20{};
    ::BareRuby::aot::Node_1* arg_21{};
    list_17 = nullptr;
    index_18 = 0;
    while (true) {
      ::BareRuby::aot::Node_1 region_19{};
      index_18 = ::BareRuby::Integer::plus(index_18, 1);
      {
        {
          list_17 = (arg_20 = index_18, arg_21 = list_17, ::BareRuby::aot::new_2(&region_19, arg_20, arg_21));
          if (::BareRuby::Integer::less(index_18, 2)) {
            goto leave_22;
          }
          if (::BareRuby::Integer::same(index_18, 4)) {
            goto leave_23;
          }
        }
        {
          ::BareRuby::Object::show(((::BareRuby::Integer::same(index_18, 2) ? true : ::BareRuby::Integer::same(index_18, 3)) ? ::BareRuby::Integer::plus(index_18, 10) : ::BareRuby::aot::value_3(list_17)));
        }
        goto end_1;
        leave_22: {
          ::BareRuby::Object::show(((::BareRuby::Integer::same(index_18, 2) ? true : ::BareRuby::Integer::same(index_18, 3)) ? ::BareRuby::Integer::plus(index_18, 10) : ::BareRuby::aot::value_3(list_17)));
          ::BareRuby::moving::leave({region_24, &region_19}, list_17);
          if (region_24.small()) region_24.start = __builtin_alloca(region_24.grow());
          ::BareRuby::moving::receive(region_24, list_17);
          continue;
        }
        leave_23: {
          ::BareRuby::Object::show(((::BareRuby::Integer::same(index_18, 2) ? true : ::BareRuby::Integer::same(index_18, 3)) ? ::BareRuby::Integer::plus(index_18, 10) : ::BareRuby::aot::value_3(list_17)));
          ::BareRuby::moving::leave({region_24, &region_19}, list_17);
          if (region_24.small()) region_24.start = __builtin_alloca(region_24.grow());
          ::BareRuby::moving::receive(region_24, list_17);
          break;
        }
        end_1:;
      }
      ::BareRuby::moving::leave({region_24, &region_19}, list_17);
      if (region_24.small()) region_24.start = __builtin_alloca(region_24.grow());
      ::BareRuby::moving::receive(region_24, list_17);
    }
    while (list_17 != nullptr) {
      ::BareRuby::Object::show(::BareRuby::aot::value_3(list_17));
      list_17 = ::BareRuby::aot::rest_4(list_17);
    }
  }
}
