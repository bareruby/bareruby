#include <cstdint>
#include <exception>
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
  ::BareRuby::Nilable<int32_t> number{};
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
::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Node_2*);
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
  int32_t arg_22{};
  ::BareRuby::aot::Node_2* arg_23{};
  arg_22 = forwarded_20;
  arg_23 = forwarded_21;
  *region_19 = ::BareRuby::aot::Node_2{};
  ::BareRuby::aot::initialize_7(region_19, arg_22, arg_23);
  return region_19;
}
::BareRuby::Nilable<int32_t> number_5(::BareRuby::aot::Node_2* self_24) {
  return self_24->number;
}
::BareRuby::aot::Node_2* following_6(::BareRuby::aot::Node_2* self_25) {
  return self_25->following;
}
::BareRuby::aot::Node_2* initialize_7(::BareRuby::aot::Node_2* self_26, int32_t number_27, ::BareRuby::aot::Node_2* following_28) {
  self_26->number = ::BareRuby::Nilable<int32_t>{true, number_27};
  return ((::BareRuby::moving::hold(self_26), self_26->following = following_28));
}
::BareRuby::aot::Node_2* head_8(::BareRuby::aot::List_1* self_29) {
  return self_29->head;
}
::BareRuby::aot::Node_2* head_set_9(::BareRuby::aot::List_1* self_30, ::BareRuby::aot::Node_2* forwarded_31) {
  return ((::BareRuby::moving::hold(self_30), self_30->head = forwarded_31));
}
void head_set_10(::BareRuby::aot::List_1* self_32) {
  self_32->head = nullptr;
}
void initialize_11(::BareRuby::aot::List_1* self_33) {
  self_33->head = nullptr;
}
void fill_12(::BareRuby::aot::List_1* self_34, int32_t count_35) {
  ::BareRuby::moving::Room region_37{};
  ::BareRuby::aot::Node_2 region_36{};
  int32_t arg_38{};
  ::BareRuby::aot::Node_2* arg_39{};
  ::BareRuby::moving::Frame frame_40{{&region_36}, {&region_37}};
  if (::BareRuby::Integer::same(count_35, 0)) {
    ::BareRuby::moving::leave({&region_36, region_37});
    return;
  }
  self_34->head = (arg_38 = count_35, arg_39 = self_34->head, ::BareRuby::aot::new_4(&region_36, arg_38, arg_39));
  ::BareRuby::moving::hold(self_34);
  ::BareRuby::aot::fill_12(self_34, ::BareRuby::Integer::minus(count_35, 1));
  if (region_37.small()) region_37.start = __builtin_alloca(region_37.grow());
  ::BareRuby::moving::receive(region_37);
  ::BareRuby::moving::leave({&region_36, region_37});
  return;
}
int32_t remember_13(::BareRuby::aot::Object* self_41, int32_t count_42) {
  ::BareRuby::moving::Room region_48{};
  int32_t value_43{};
  ::BareRuby::aot::Node_2 region_44{};
  int32_t arg_45{};
  ::BareRuby::aot::Node_2* arg_46{};
  int32_t received_47{};
  ::BareRuby::moving::Frame frame_49{{&region_44}, {&region_48}};
  latest_16 = (arg_45 = count_42, arg_46 = latest_16, ::BareRuby::aot::new_4(&region_44, arg_45, arg_46));
  if (::BareRuby::Integer::same(count_42, 0)) {
    value_43 = 0;
  } else {
    received_47 = ::BareRuby::aot::remember_13(self_41, ::BareRuby::Integer::minus(count_42, 1));
    if (region_48.small()) region_48.start = __builtin_alloca(region_48.grow());
    ::BareRuby::moving::receive(region_48);
    value_43 = received_47;
  }
  ::BareRuby::moving::leave({&region_44, region_48}, &::BareRuby::aot::storages_17);
  return value_43;
}
void drain_14(::BareRuby::aot::Object* self_50, ::BareRuby::aot::List_1* list_51, int32_t count_52) {
  ::BareRuby::moving::Room region_61{};
  ::BareRuby::aot::Node_2 region_53{};
  ::BareRuby::aot::List_1 region_54{};
  ::BareRuby::aot::List_1* arg_55{};
  int32_t arg_56{};
  ::BareRuby::aot::Node_2* arg_57{};
  ::BareRuby::aot::Node_2* arg_58{};
  ::BareRuby::aot::List_1* arg_59{};
  int32_t arg_60{};
  ::BareRuby::moving::Frame frame_62{{&region_53, &region_54}, {&region_61}};
  (arg_55 = list_51, arg_58 = (arg_56 = count_52, arg_57 = ::BareRuby::aot::head_8(list_51), ::BareRuby::aot::new_4(&region_53, arg_56, arg_57)), ::BareRuby::aot::head_set_9(arg_55, arg_58));
  if (::BareRuby::Integer::same(count_52, 0)) {
  } else {
    (arg_59 = list_51, arg_60 = ::BareRuby::Integer::minus(count_52, 1), ::BareRuby::aot::drain_14(self_50, arg_59, arg_60));
    if (region_61.small()) region_61.start = __builtin_alloca(region_61.grow());
    ::BareRuby::moving::receive(region_61);
  }
  list_51 = ::BareRuby::aot::new_3(&region_54);
  ::BareRuby::aot::head_set_10(list_51);
  ::BareRuby::moving::leave({&region_53, region_61, &region_54});
  return;
}
int32_t total_15(::BareRuby::aot::Object* self_63, ::BareRuby::aot::Node_2* node_64) {
  int32_t sum_65{};
  int32_t arg_66{};
  ::BareRuby::Nilable<int32_t> arg_67{};
  sum_65 = 0;
  while (node_64 != nullptr) {
    sum_65 = (arg_66 = sum_65, arg_67 = ::BareRuby::aot::number_5(node_64), (arg_67.present ? ::BareRuby::Integer::plus(arg_66, arg_67.value) : (std::terminate(), int32_t{})));
    node_64 = ::BareRuby::aot::following_6(node_64);
  }
  return sum_65;
}
}
namespace BareRuby::moving {
void drop_holders() { drop<::BareRuby::aot::Node_2>(); drop<::BareRuby::aot::List_1>(); }
void detach_holders() { detach<::BareRuby::aot::Node_2>(); detach<::BareRuby::aot::List_1>(); }
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room region_71{};
    ::BareRuby::moving::Room region_72{};
    ::BareRuby::moving::Room region_73{};
    ::BareRuby::moving::Room region_74{};
    ::BareRuby::aot::Object* self_68{&main_object};
    ::BareRuby::aot::List_1* list_69{};
    ::BareRuby::aot::List_1 region_70{};
    list_69 = ::BareRuby::aot::new_3(&region_70);
    ::BareRuby::aot::fill_12(list_69, 3);
    if (region_71.small()) region_71.start = __builtin_alloca(region_71.grow());
    ::BareRuby::moving::receive(region_71);
    ::BareRuby::Object::show(::BareRuby::aot::total_15(self_68, ::BareRuby::aot::head_8(list_69)));
    ::BareRuby::aot::remember_13(self_68, 4);
    if (region_72.small()) region_72.start = __builtin_alloca(region_72.grow());
    ::BareRuby::moving::receive(region_72);
    ::BareRuby::aot::remember_13(self_68, 1);
    if (region_73.small()) region_73.start = __builtin_alloca(region_73.grow());
    ::BareRuby::moving::receive(region_73);
    ::BareRuby::Object::show(::BareRuby::aot::total_15(self_68, ::BareRuby::aot::latest_16));
    ::BareRuby::aot::drain_14(self_68, list_69, 2);
    if (region_74.small()) region_74.start = __builtin_alloca(region_74.grow());
    ::BareRuby::moving::receive(region_74);
    ::BareRuby::Object::show(::BareRuby::aot::total_15(self_68, ::BareRuby::aot::head_8(list_69)));
  }
}
