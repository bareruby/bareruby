#include <cstdint>
#include "nilable.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct List_1;
struct Node_2;
struct Object {};
struct List_1 : ::BareRuby::moving::Movable {
  ::BareRuby::aot::Node_2* head{};
};
struct Node_2 : ::BareRuby::moving::Movable {
  int32_t number{};
  ::BareRuby::aot::Node_2* following{};
};
::BareRuby::aot::Node_2* latest_16{};
void visit_references(List_1& object) {
  ::BareRuby::moving::visit(object.head);
}
void visit_references(Node_2& object) {
  ::BareRuby::moving::visit(object.following);
}
struct Storages_17 : ::BareRuby::moving::Movable {} storages_17{};
void visit_references(Storages_17&) {
  ::BareRuby::moving::visit(latest_16);
}
::BareRuby::aot::List_1* new_3(::BareRuby::aot::List_1*);
::BareRuby::aot::Node_2* new_4(::BareRuby::aot::Node_2*, int32_t, ::BareRuby::aot::Node_2*);
int32_t number_5(::BareRuby::aot::Node_2*);
::BareRuby::aot::Node_2* following_6(::BareRuby::aot::Node_2*);
::BareRuby::aot::Node_2* initialize_7(::BareRuby::aot::Node_2*, int32_t, ::BareRuby::aot::Node_2*);
::BareRuby::aot::Node_2* head_8(::BareRuby::aot::List_1*);
::BareRuby::aot::Node_2* head_set_9(::BareRuby::aot::List_1*, ::BareRuby::aot::Node_2*);
void head_set_10(::BareRuby::aot::List_1*);
void initialize_11(::BareRuby::aot::List_1*);
void fill_12(::BareRuby::aot::List_1*, int32_t);
int32_t remember_13(::BareRuby::aot::Object*, int32_t);
void drain_14(::BareRuby::aot::Object*, ::BareRuby::aot::List_1*, int32_t);
int32_t total_15(::BareRuby::aot::Object*, ::BareRuby::aot::Node_2*);
::BareRuby::aot::List_1* new_3(::BareRuby::aot::List_1* region_18) {
  *region_18 = ::BareRuby::aot::List_1{};
  ::BareRuby::aot::initialize_11(region_18);
  return region_18;
}
::BareRuby::aot::Node_2* new_4(::BareRuby::aot::Node_2* region_19, int32_t forwarded_20, ::BareRuby::aot::Node_2* forwarded_21) {
  *region_19 = ::BareRuby::aot::Node_2{};
  ::BareRuby::aot::initialize_7(region_19, forwarded_20, forwarded_21);
  return region_19;
}
int32_t number_5(::BareRuby::aot::Node_2* self_22) {
  return self_22->number;
}
::BareRuby::aot::Node_2* following_6(::BareRuby::aot::Node_2* self_23) {
  return self_23->following;
}
::BareRuby::aot::Node_2* initialize_7(::BareRuby::aot::Node_2* self_24, int32_t number_25, ::BareRuby::aot::Node_2* following_26) {
  self_24->number = number_25;
  return ((::BareRuby::moving::hold(self_24), self_24->following = following_26));
}
::BareRuby::aot::Node_2* head_8(::BareRuby::aot::List_1* self_27) {
  return self_27->head;
}
::BareRuby::aot::Node_2* head_set_9(::BareRuby::aot::List_1* self_28, ::BareRuby::aot::Node_2* forwarded_29) {
  return ((::BareRuby::moving::hold(self_28), self_28->head = forwarded_29));
}
void head_set_10(::BareRuby::aot::List_1* self_30) {
  self_30->head = nullptr;
}
void initialize_11(::BareRuby::aot::List_1* self_31) {
  self_31->head = nullptr;
}
void fill_12(::BareRuby::aot::List_1* self_32, int32_t count_33) {
  ::BareRuby::moving::Room region_35{};
  ::BareRuby::aot::Node_2 region_34{};
  ::BareRuby::aot::Node_2* arg_36{};
  ::BareRuby::moving::Frame frame_37{&region_34, &region_35};
  if (::BareRuby::Integer::same(count_33, 0)) {
    ::BareRuby::moving::leave({&region_34, region_35});
    return;
  }
  self_32->head = (arg_36 = self_32->head, ::BareRuby::aot::new_4(&region_34, count_33, arg_36));
  ::BareRuby::moving::hold(self_32);
  ::BareRuby::aot::fill_12(self_32, ::BareRuby::Integer::minus(count_33, 1));
  if (region_35.small()) region_35.start = __builtin_alloca(region_35.grow());
  ::BareRuby::moving::receive(region_35);
  ::BareRuby::moving::leave({&region_34, region_35});
  return;
}
int32_t remember_13(::BareRuby::aot::Object* self_38, int32_t count_39) {
  ::BareRuby::moving::Room region_44{};
  int32_t value_40{};
  ::BareRuby::aot::Node_2 region_41{};
  ::BareRuby::aot::Node_2* arg_42{};
  int32_t received_43{};
  ::BareRuby::moving::Frame frame_45{&region_41, &region_44};
  latest_16 = (arg_42 = latest_16, ::BareRuby::aot::new_4(&region_41, count_39, arg_42));
  if (::BareRuby::Integer::same(count_39, 0)) {
    value_40 = 0;
  } else {
    received_43 = ::BareRuby::aot::remember_13(self_38, ::BareRuby::Integer::minus(count_39, 1));
    if (region_44.small()) region_44.start = __builtin_alloca(region_44.grow());
    ::BareRuby::moving::receive(region_44);
    value_40 = received_43;
  }
  ::BareRuby::moving::leave({&region_41, region_44}, &::BareRuby::aot::storages_17);
  return value_40;
}
void drain_14(::BareRuby::aot::Object* self_46, ::BareRuby::aot::List_1* list_47, int32_t count_48) {
  ::BareRuby::moving::Room region_54{};
  ::BareRuby::aot::Node_2 region_49{};
  ::BareRuby::aot::List_1 region_50{};
  ::BareRuby::aot::Node_2* arg_51{};
  ::BareRuby::aot::Node_2* arg_52{};
  int32_t arg_53{};
  ::BareRuby::moving::Frame frame_55{&region_49, &region_50, &region_54};
  (arg_52 = (arg_51 = ::BareRuby::aot::head_8(list_47), ::BareRuby::aot::new_4(&region_49, count_48, arg_51)), ::BareRuby::aot::head_set_9(list_47, arg_52));
  if (::BareRuby::Integer::same(count_48, 0)) {
  } else {
    (arg_53 = ::BareRuby::Integer::minus(count_48, 1), ::BareRuby::aot::drain_14(self_46, list_47, arg_53));
    if (region_54.small()) region_54.start = __builtin_alloca(region_54.grow());
    ::BareRuby::moving::receive(region_54);
  }
  list_47 = ::BareRuby::aot::new_3(&region_50);
  ::BareRuby::aot::head_set_10(list_47);
  ::BareRuby::moving::leave({&region_49, region_54, &region_50});
  return;
}
int32_t total_15(::BareRuby::aot::Object* self_56, ::BareRuby::aot::Node_2* node_57) {
  int32_t sum_58{};
  int32_t arg_59{};
  sum_58 = 0;
  while (node_57 != nullptr) {
    sum_58 = (arg_59 = ::BareRuby::aot::number_5(node_57), ::BareRuby::Integer::plus(sum_58, arg_59));
    node_57 = ::BareRuby::aot::following_6(node_57);
  }
  return sum_58;
}
}
namespace BareRuby::moving {
void drop_holders() { drop<::BareRuby::aot::Node_2>(); drop<::BareRuby::aot::List_1>(); }
void detach_holders() { detach<::BareRuby::aot::Node_2>(); detach<::BareRuby::aot::List_1>(); }
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room region_63{};
    ::BareRuby::moving::Room region_64{};
    ::BareRuby::moving::Room region_65{};
    ::BareRuby::moving::Room region_66{};
    ::BareRuby::aot::Object* self_60{&main_object};
    ::BareRuby::aot::List_1* list_61{};
    ::BareRuby::aot::List_1 region_62{};
    list_61 = ::BareRuby::aot::new_3(&region_62);
    ::BareRuby::aot::fill_12(list_61, 3);
    if (region_63.small()) region_63.start = __builtin_alloca(region_63.grow());
    ::BareRuby::moving::receive(region_63);
    ::BareRuby::Object::show(::BareRuby::aot::total_15(self_60, ::BareRuby::aot::head_8(list_61)));
    ::BareRuby::aot::remember_13(self_60, 4);
    if (region_64.small()) region_64.start = __builtin_alloca(region_64.grow());
    ::BareRuby::moving::receive(region_64);
    ::BareRuby::aot::remember_13(self_60, 1);
    if (region_65.small()) region_65.start = __builtin_alloca(region_65.grow());
    ::BareRuby::moving::receive(region_65);
    ::BareRuby::Object::show(::BareRuby::aot::total_15(self_60, ::BareRuby::aot::latest_16));
    ::BareRuby::aot::drain_14(self_60, list_61, 2);
    if (region_66.small()) region_66.start = __builtin_alloca(region_66.grow());
    ::BareRuby::moving::receive(region_66);
    ::BareRuby::Object::show(::BareRuby::aot::total_15(self_60, ::BareRuby::aot::head_8(list_61)));
  }
}
