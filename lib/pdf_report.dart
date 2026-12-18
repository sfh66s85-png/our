import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Offline, Arabic-capable PDF. Each page is drawn with Flutter's text engine
/// so script shaping and RTL are retained without downloading any fonts.
class PdfReport {
  static Future<Uint8List> build({
    required String title, required String subtitle, required List<String> headers,
    required List<List<String>> rows, required bool rtl,
  }) async {
    const width = 1240, height = 1754, rowsPerPage = 24;
    if (rows.length > 730) throw const FormatException("Report too large");
    final pages = <Uint8List>[];
    final count = (rows.length / rowsPerPage).ceil().clamp(1, 31).toInt();
    for (var page = 0; page < count; page++) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawColor(Colors.white, BlendMode.src);
      final navy = const Color(0xff12324a), teal = const Color(0xff0b817a);
      canvas.drawRect(const Rect.fromLTWH(0,0,1240,12),Paint()..color=teal);
      void text(String value,double x,double y,double w,double size,{Color color=const Color(0xff183347),FontWeight weight=FontWeight.w500,int maxLines=1}) {
        final tp = TextPainter(
          text: TextSpan(text:value,style:TextStyle(fontSize:size,color:color,fontWeight:weight,height:1.22)),
          textDirection: rtl?TextDirection.rtl:TextDirection.ltr,
          textAlign: rtl?TextAlign.right:TextAlign.left,maxLines:maxLines,ellipsis:'…',
        )..layout(maxWidth:w);
        tp.paint(canvas,Offset(x,y));
        tp.dispose();
      }
      text('OUR TEAM',54,46,1132,28,color:teal,weight:FontWeight.w800);
      text(title,54,93,1132,43,color:navy,weight:FontWeight.w800);
      text(subtitle,54,162,1132,27,maxLines:2);
      const top = 235.0, rowHeight=55.0, left=54.0, tableWidth=1132.0;
      final col = tableWidth / headers.length;
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(left,top,tableWidth,rowHeight),const Radius.circular(7)),Paint()..color=navy);
      for (var i=0;i<headers.length;i++) {
        final colIndex=rtl?headers.length-1-i:i;
        text(headers[i],left+colIndex*col+9,top+12,col-18,26,color:Colors.white,weight:FontWeight.w700);
      }
      final chunk=rows.skip(page*rowsPerPage).take(rowsPerPage).toList();
      for (var r=0;r<chunk.length;r++) {
        final y=top+(r+1)*rowHeight;
        if (r.isEven) canvas.drawRect(Rect.fromLTWH(left,y,tableWidth,rowHeight),Paint()..color=const Color(0xffeef4f7));
        for (var i=0;i<headers.length;i++) {
          final ci=rtl?headers.length-1-i:i;
          text(i<chunk[r].length?chunk[r][i]:'',left+ci*col+9,y+10,col-18,24,maxLines:2);
        }
      }
      canvas.drawLine(const Offset(54,1650),const Offset(1186,1650),Paint()..color=teal..strokeWidth=3);
      text('Our Team  •  ${page+1} / $count',54,1670,1132,24,color:navy);
      final picture=recorder.endRecording();
      final image=await picture.toImage(width,height);
      final rgba=(await image.toByteData(format:ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
      final rgb=Uint8List(width*height*3);
      for(var i=0,j=0;i<rgba.length;i+=4){rgb[j++]=rgba[i];rgb[j++]=rgba[i+1];rgb[j++]=rgba[i+2];}
      pages.add(Uint8List.fromList(zlib.encode(rgb)));
      image.dispose();picture.dispose();
    }
    final b=BytesBuilder(copy:false), offsets=<int>[0];
    void ascii(String s)=>b.add(asciiEncode(s));
    void object(int id,String body,{Uint8List? stream}) {
      if(id!=offsets.length) throw StateError('PDF object order');
      offsets.add(b.length);ascii('$id 0 obj\n$body');
      if(stream!=null){ascii('\nstream\n');b.add(stream);ascii('\nendstream');}
      ascii('\nendobj\n');
    }
    ascii('%PDF-1.4\n');
    object(1,'<< /Type /Catalog /Pages 2 0 R >>');
    final kids = List.generate(pages.length,(i)=>"${3+i*3} 0 R").join(" ");
    object(2,'<< /Type /Pages /Count ${pages.length} /Kids [$kids] >>');
    for(var i=0;i<pages.length;i++){
      final id=3+i*3,img=id+1,content=id+2;
      object(id,'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /XObject << /I $img 0 R >> >> /Contents $content 0 R >>');
      object(img,'<< /Type /XObject /Subtype /Image /Width $width /Height $height /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode /Length ${pages[i].length} >>',stream:pages[i]);
      final commands=Uint8List.fromList(asciiEncode('q 595 0 0 842 0 0 cm /I Do Q'));
      object(content,'<< /Length ${commands.length} >>',stream:commands);
    }
    final xref=b.length;
    ascii('xref\n0 ${offsets.length}\n0000000000 65535 f \n');
    for(final pos in offsets.skip(1)) {ascii('${pos.toString().padLeft(10,"0")} 00000 n \n');}
    ascii('trailer\n<< /Size ${offsets.length} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n');
    return b.takeBytes();
  }
  static List<int> asciiEncode(String s)=>ascii.encode(s);
}
