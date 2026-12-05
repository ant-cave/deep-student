import "dart:convert";
import "package:ds_flutter_client/client.dart";
Future<void> main() async {
  final c = DsProtocolClient("ws://127.0.0.1:1428/api/ws?token=dsf-K5BTdVAboBmaaJX1tSBBZ46PFlhyFW");
  await c.connect();
  final r1 = await c.invoke("notes_create", {"subject": null, "note": {"title": "tagprobe1", "content_md": "x", "tags": ["probeA", "probeB"]}});
  print("create ok=${r1.ok} tags=${((r1.decoded as Map)["tags"])}");
  await Future.delayed(Duration(milliseconds: 1500));
  final r2 = await c.invoke("notes_list_tags", {"subject": null});
  print("list_tags=${r2.decoded}");
  // update 路径再试
  final id = (r1.decoded as Map)["id"];
  final r3 = await c.invoke("notes_update", {"subject": null, "note": {"id": id, "tags": ["probeC"]}});
  print("update tags=${(r3.decoded as Map)["tags"]}");
  final r4 = await c.invoke("notes_list_tags", {"subject": null});
  print("list_tags_after_update=${r4.decoded}");
  await c.invoke("notes_delete", {"subject": null, "id": id});
}
