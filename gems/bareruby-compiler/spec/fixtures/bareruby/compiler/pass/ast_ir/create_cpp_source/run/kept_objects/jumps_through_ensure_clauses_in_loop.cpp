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
  *region_6 = ::BareRuby::aot::Node_1{};
  ::BareRuby::aot::initialize_5(region_6, forwarded_7, forwarded_8);
  return region_6;
}
int32_t value_3(::BareRuby::aot::Node_1* self_9) {
  return self_9->value;
}
::BareRuby::aot::Node_1* rest_4(::BareRuby::aot::Node_1* self_10) {
  return self_10->rest;
}
::BareRuby::aot::Node_1* initialize_5(::BareRuby::aot::Node_1* self_11, int32_t value_12, ::BareRuby::aot::Node_1* rest_13) {
  self_11->value = value_12;
  return (self_11->rest = rest_13);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room region_20{};
    ::BareRuby::aot::Object* self_14{&main_object};
    ::BareRuby::aot::Node_1* list_15{};
    int32_t index_16{};
    list_15 = nullptr;
    index_16 = 0;
    while (true) {
      ::BareRuby::aot::Node_1 region_17{};
      index_16 = ::BareRuby::Integer::plus(index_16, 1);
      {
        {
          list_15 = ::BareRuby::aot::new_2(&region_17, index_16, list_15);
          if (::BareRuby::Integer::less(index_16, 2)) {
            goto leave_18;
          }
          if (::BareRuby::Integer::same(index_16, 4)) {
            goto leave_19;
          }
        }
        {
          ::BareRuby::Object::show(((::BareRuby::Integer::same(index_16, 2) ? true : ::BareRuby::Integer::same(index_16, 3)) ? ::BareRuby::Integer::plus(index_16, 10) : ::BareRuby::aot::value_3(list_15)));
        }
        goto end_1;
        leave_18: {
          ::BareRuby::Object::show(((::BareRuby::Integer::same(index_16, 2) ? true : ::BareRuby::Integer::same(index_16, 3)) ? ::BareRuby::Integer::plus(index_16, 10) : ::BareRuby::aot::value_3(list_15)));
          ::BareRuby::moving::leave({region_20, &region_17}, list_15);
          if (region_20.small()) region_20.start = __builtin_alloca(region_20.grow());
          ::BareRuby::moving::receive(region_20, list_15);
          continue;
        }
        leave_19: {
          ::BareRuby::Object::show(((::BareRuby::Integer::same(index_16, 2) ? true : ::BareRuby::Integer::same(index_16, 3)) ? ::BareRuby::Integer::plus(index_16, 10) : ::BareRuby::aot::value_3(list_15)));
          ::BareRuby::moving::leave({region_20, &region_17}, list_15);
          if (region_20.small()) region_20.start = __builtin_alloca(region_20.grow());
          ::BareRuby::moving::receive(region_20, list_15);
          break;
        }
        end_1:;
      }
      ::BareRuby::moving::leave({region_20, &region_17}, list_15);
      if (region_20.small()) region_20.start = __builtin_alloca(region_20.grow());
      ::BareRuby::moving::receive(region_20, list_15);
    }
    while (list_15 != nullptr) {
      ::BareRuby::Object::show(::BareRuby::aot::value_3(list_15));
      list_15 = ::BareRuby::aot::rest_4(list_15);
    }
  }
}
