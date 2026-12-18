// Optional authoring step. The offline test suite uses the supplied, synthetic OOXML seed.
import { Presentation, PresentationFile } from "@oai/artifact-tool";
import fs from "node:fs/promises";
const deck = Presentation.create({slideSize:{width:1280,height:720}});
const pages = [
  ["Atlas", "December campaign", "Performance report for December 2026"],
  ["Campaign activity", "How visitors signed up", "The campaign recorded visits, unique visitors and sign-ups."],
  ["Traffic", "500 visits", "A person can visit more than once."],
  ["Reach", "400 unique visitors", "Each visitor counts once for December."],
  ["Repeat visits", "1.25 visits per visitor", "500 visits divided by 400 unique visitors"],
  ["Registrations", "84 sign-ups", "These registrations form the numerator of the conversion rate."],
  ["Atlas | December 2026", "Conversion rate 24.0%", "The appendix lists the source counts for December."]
];
for (const [i,[head,claim,note]] of pages.entries()) {
  const slide=deck.slides.add();
  const dark=[0,6].includes(i);
  slide.background.fill=dark?"#122C38":"#F6F4EC";
  function text(name,content,top,height,size,bold,color) {
    const s=slide.shapes.add({geometry:"textbox",name,position:{left:82,top,width:1120,height},
      fill:"none",line:{fill:"none",style:"solid",width:0}});
    s.text=content;
    s.text.style={fontSize:size,bold,typeface:"Arial",color,verticalAlignment:"middle"};
  }
  text("heading",head,64,76,44,true,dark?"#83E8CF":"#00765F");
  text("metric",claim,238,128,84,true,dark?"#FFFFFF":"#122C38");
  text("context",note,381,90,31,false,dark?"#CEE3E5":"#34515D");
  text("source","Synthetic campaign data     /     December 2026                                      "+(i+1)+" of 7",600,56,23,false,dark?"#A7C8CC":"#4D656E");
  const blob=await deck.export({slide,format:"png",scale:0.55});
  await fs.writeFile("slide-"+(i+1)+".png",new Uint8Array(await blob.arrayBuffer()));
}
await (await PresentationFile.exportPptx(deck)).save("candidate.pptx");
