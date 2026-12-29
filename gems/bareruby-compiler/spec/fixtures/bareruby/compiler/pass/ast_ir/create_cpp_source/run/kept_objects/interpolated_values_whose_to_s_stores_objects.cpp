#include <cstdint>
#include "nilable.hpp"
#include "string.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
const ::BareRuby::String string_37{"tag", 3};
const ::BareRuby::String string_47{" ", 1};
}

namespace BareRuby::aot {
struct Tag_1;
struct Link_2;
struct Object {};
struct Tag_1 {
  int32_t count{};
};
struct Link_2 : ::BareRuby::moving::Movable {
  int32_t value{};
  ::BareRuby::aot::Link_2* older{};
};
::BareRuby::aot::Link_2* links_11{};
void visit_references(Link_2& object) {
  ::BareRuby::moving::visit(object.older);
}
struct Storages_12 : ::BareRuby::moving::Movable {} storages_12{};
void visit_references(Storages_12&) {
  ::BareRuby::moving::visit(links_11);
}
::BareRuby::aot::Tag_1* new_3(::BareRuby::aot::Tag_1*, int32_t);
::BareRuby::aot::Link_2* new_4(::BareRuby::aot::Link_2*, int32_t, ::BareRuby::aot::Link_2*);
int32_t value_5(::BareRuby::aot::Link_2*);
::BareRuby::aot::Link_2* older_6(::BareRuby::aot::Link_2*);
::BareRuby::aot::Link_2* initialize_7(::BareRuby::aot::Link_2*, int32_t, ::BareRuby::aot::Link_2*);
int32_t initialize_8(::BareRuby::aot::Tag_1*, int32_t);
void add_9(::BareRuby::aot::Tag_1*, int32_t);
::BareRuby::String* to_s_10(::BareRuby::aot::Tag_1*);
::BareRuby::aot::Tag_1* new_3(::BareRuby::aot::Tag_1* region_13, int32_t forwarded_14) {
  *region_13 = ::BareRuby::aot::Tag_1{};
  ::BareRuby::aot::initialize_8(region_13, forwarded_14);
  return region_13;
}
::BareRuby::aot::Link_2* new_4(::BareRuby::aot::Link_2* region_15, int32_t forwarded_16, ::BareRuby::aot::Link_2* forwarded_17) {
  int32_t arg_18{};
  ::BareRuby::aot::Link_2* arg_19{};
  arg_18 = forwarded_16;
  arg_19 = forwarded_17;
  *region_15 = ::BareRuby::aot::Link_2{};
  ::BareRuby::aot::initialize_7(region_15, arg_18, arg_19);
  return region_15;
}
int32_t value_5(::BareRuby::aot::Link_2* self_20) {
  return self_20->value;
}
::BareRuby::aot::Link_2* older_6(::BareRuby::aot::Link_2* self_21) {
  return self_21->older;
}
::BareRuby::aot::Link_2* initialize_7(::BareRuby::aot::Link_2* self_22, int32_t value_23, ::BareRuby::aot::Link_2* older_24) {
  self_22->value = value_23;
  return ((::BareRuby::moving::hold(self_22), self_22->older = older_24));
}
int32_t initialize_8(::BareRuby::aot::Tag_1* self_25, int32_t count_26) {
  return (self_25->count = count_26);
}
void add_9(::BareRuby::aot::Tag_1* self_27, int32_t count_28) {
  ::BareRuby::moving::Room region_30{};
  ::BareRuby::aot::Link_2 region_29{};
  int32_t arg_31{};
  ::BareRuby::aot::Link_2* arg_32{};
  ::BareRuby::moving::Frame frame_33{{&region_29}, {&region_30}};
  if (::BareRuby::Integer::same(count_28, 0)) {
    ::BareRuby::moving::leave({&region_29, region_30}, &::BareRuby::aot::storages_12);
    return;
  }
  links_11 = (arg_31 = count_28, arg_32 = links_11, ::BareRuby::aot::new_4(&region_29, arg_31, arg_32));
  ::BareRuby::aot::add_9(self_27, ::BareRuby::Integer::minus(count_28, 1));
  if (region_30.small()) region_30.start = __builtin_alloca(region_30.grow());
  ::BareRuby::moving::receive(region_30);
  ::BareRuby::moving::leave({&region_29, region_30}, &::BareRuby::aot::storages_12);
  return;
}
::BareRuby::String* to_s_10(::BareRuby::aot::Tag_1* self_34) {
  ::BareRuby::moving::Room region_36{};
  ::BareRuby::String* value_35{};
  ::BareRuby::moving::Frame frame_38{{}, {&region_36}};
  ::BareRuby::aot::add_9(self_34, self_34->count);
  if (region_36.small()) region_36.start = __builtin_alloca(region_36.grow());
  ::BareRuby::moving::receive(region_36);
  value_35 = const_cast<::BareRuby::String*>(&::BareRuby::aot::string_37);
  ::BareRuby::moving::leave({region_36}, &::BareRuby::aot::storages_12);
  return value_35;
}
}
namespace BareRuby::moving {
void drop_holders() { drop<::BareRuby::aot::Link_2>(); }
void detach_holders() { detach<::BareRuby::aot::Link_2>(); }
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::moving::Room region_46{};
    ::BareRuby::moving::Room region_51{};
    ::BareRuby::aot::Object* self_39{&main_object};
    ::BareRuby::aot::Link_2* link_40{};
    ::BareRuby::String* arg_42{};
    ::BareRuby::aot::Tag_1* value_43{};
    ::BareRuby::aot::Tag_1 region_44{};
    ::BareRuby::String* text_45{};
    ::BareRuby::aot::Tag_1* value_48{};
    ::BareRuby::aot::Tag_1 region_49{};
    ::BareRuby::String* text_50{};
    std::array<const ::BareRuby::String*, 3> parts_52{};
    void* bytes_53{};
    ::BareRuby::String region_41{};
    ::BareRuby::aot::links_11 = nullptr;
    value_43 = ::BareRuby::aot::new_3(&region_44, 3);
    text_45 = ::BareRuby::aot::to_s_10(value_43);
    if (region_46.small()) region_46.start = __builtin_alloca(region_46.grow());
    ::BareRuby::moving::receive(region_46);
    value_48 = ::BareRuby::aot::new_3(&region_49, 2);
    text_50 = ::BareRuby::aot::to_s_10(value_48);
    if (region_51.small()) region_51.start = __builtin_alloca(region_51.grow());
    ::BareRuby::moving::receive(region_51);
    parts_52 = {text_45, &::BareRuby::aot::string_47, text_50};
    bytes_53 = __builtin_alloca(::BareRuby::joined_length(parts_52));
    region_41 = ::BareRuby::join(parts_52, bytes_53);
    arg_42 = &region_41;
    ::BareRuby::Object::show(arg_42);
    link_40 = ::BareRuby::aot::links_11;
    while (link_40 != nullptr) {
      ::BareRuby::Object::print(::BareRuby::aot::value_5(link_40));
      link_40 = ::BareRuby::aot::older_6(link_40);
    }
  }
}
