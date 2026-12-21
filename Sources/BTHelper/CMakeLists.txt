cmake_minimum_required(VERSION 3.18)
project(phoneheadset_bt C)

set(CMAKE_C_STANDARD 11)
set(BTSTACK_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../../third_party/btstack")

include_directories(
  "${CMAKE_CURRENT_SOURCE_DIR}"
  "${BTSTACK_ROOT}/src"
  "${BTSTACK_ROOT}/src/classic"
  "${BTSTACK_ROOT}/platform/posix"
  "${BTSTACK_ROOT}/3rd-party/bluedroid/decoder/include"
  "${BTSTACK_ROOT}/3rd-party/bluedroid/encoder/include"
  "${BTSTACK_ROOT}/3rd-party/md5"
  "${BTSTACK_ROOT}/3rd-party/micro-ecc"
  "${BTSTACK_ROOT}/3rd-party/rijndael"
  "${BTSTACK_ROOT}/3rd-party/yxml"
)

file(GLOB BTSTACK_CORE
  "${BTSTACK_ROOT}/src/ad_parser.c"
  "${BTSTACK_ROOT}/src/btstack_audio.c"
  "${BTSTACK_ROOT}/src/btstack_base64_decoder.c"
  "${BTSTACK_ROOT}/src/btstack_linked_list.c"
  "${BTSTACK_ROOT}/src/btstack_memory.c"
  "${BTSTACK_ROOT}/src/btstack_memory_pool.c"
  "${BTSTACK_ROOT}/src/btstack_ring_buffer.c"
  "${BTSTACK_ROOT}/src/btstack_run_loop.c"
  "${BTSTACK_ROOT}/src/btstack_tlv.c"
  "${BTSTACK_ROOT}/src/btstack_util.c"
  "${BTSTACK_ROOT}/src/hci.c"
  "${BTSTACK_ROOT}/src/hci_cmd.c"
  "${BTSTACK_ROOT}/src/hci_dump.c"
  "${BTSTACK_ROOT}/src/hci_event.c"
  "${BTSTACK_ROOT}/src/hci_event_builder.c"
  "${BTSTACK_ROOT}/src/l2cap.c"
  "${BTSTACK_ROOT}/src/l2cap_signaling.c"
)

file(GLOB BTSTACK_CLASSIC
  "${BTSTACK_ROOT}/src/classic/btstack_cvsd_plc.c"
  "${BTSTACK_ROOT}/src/classic/btstack_link_key_db_memory.c"
  "${BTSTACK_ROOT}/src/classic/btstack_link_key_db_tlv.c"
  "${BTSTACK_ROOT}/src/classic/btstack_sbc_bluedroid.c"
  "${BTSTACK_ROOT}/src/classic/btstack_sbc_decoder_bluedroid.c"
  "${BTSTACK_ROOT}/src/classic/btstack_sbc_encoder_bluedroid.c"
  "${BTSTACK_ROOT}/src/classic/btstack_sbc_plc.c"
  "${BTSTACK_ROOT}/src/classic/goep_client.c"
  "${BTSTACK_ROOT}/src/classic/hfp.c"
  "${BTSTACK_ROOT}/src/classic/hfp_codec.c"
  "${BTSTACK_ROOT}/src/classic/hfp_hf.c"
  "${BTSTACK_ROOT}/src/classic/hfp_msbc.c"
  "${BTSTACK_ROOT}/src/classic/obex_iterator.c"
  "${BTSTACK_ROOT}/src/classic/obex_message_builder.c"
  "${BTSTACK_ROOT}/src/classic/obex_parser.c"
  "${BTSTACK_ROOT}/src/classic/obex_srm_client.c"
  "${BTSTACK_ROOT}/src/classic/pbap_client.c"
  "${BTSTACK_ROOT}/src/classic/rfcomm.c"
  "${BTSTACK_ROOT}/src/classic/sdp_client.c"
  "${BTSTACK_ROOT}/src/classic/sdp_client_rfcomm.c"
  "${BTSTACK_ROOT}/src/classic/sdp_server.c"
  "${BTSTACK_ROOT}/src/classic/sdp_util.c"
)

file(GLOB BLUEDROID_DEC "${BTSTACK_ROOT}/3rd-party/bluedroid/decoder/srce/*.c")
file(GLOB BLUEDROID_ENC "${BTSTACK_ROOT}/3rd-party/bluedroid/encoder/srce/*.c")

add_executable(phoneheadset-bt
  main.c
  skywalk_transport.c
  coreaudio_bridge.c
  ${BTSTACK_CORE}
  ${BTSTACK_CLASSIC}
  ${BLUEDROID_DEC}
  ${BLUEDROID_ENC}
  "${BTSTACK_ROOT}/platform/posix/btstack_run_loop_posix.c"
  "${BTSTACK_ROOT}/platform/posix/btstack_tlv_posix.c"
  "${BTSTACK_ROOT}/3rd-party/md5/md5.c"
  "${BTSTACK_ROOT}/3rd-party/micro-ecc/uECC.c"
  "${BTSTACK_ROOT}/3rd-party/rijndael/rijndael.c"
  "${BTSTACK_ROOT}/3rd-party/yxml/yxml.c"
)

target_link_libraries(phoneheadset-bt
  "-framework CoreFoundation"
  "-framework IOKit"
  "-framework AudioToolbox"
  "-framework CoreAudio"
)
