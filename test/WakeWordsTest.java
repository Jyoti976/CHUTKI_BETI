import ai.chutki.chutki_beti.ToolPolicy;
import ai.chutki.chutki_beti.WakeWords;
public class WakeWordsTest {
  public static void main(String[] args) {
    var policy = ToolPolicy.INSTANCE;
    for(String tool : new String[]{"dial","sms","email","whatsapp","research","unknown"})
      assert !policy.allowed(tool,"yes, send it");
    for(String arg : new String[]{"Phone Pe","ＵＰＩ","paytm://x","google pay","बैंक","p.a.y.t.m","ＰＡＹ","p।a।y।t।m","रुपये भेजो","scan QR"})
      assert !policy.allowed("maps",arg);
    assert policy.allowed("maps","Delhi");
    assert !policy.handlers("maps").contains("com.android.vending");
    var wake = WakeWords.INSTANCE;
    assert wake.parse("हे चुटकी सुनो","Mira",false).equals("सुनो");
    assert wake.isStop(wake.parse("अभी आराम करो","Mira",false));
    assert wake.isStop(wake.parse("turn off microphone","Mira",false));
    assert wake.parse("Hey Mira help","Mira",false).equals("help");
    assert wake.parse("मेरी प्यारी चुटकी समय","Mira",false).equals("समय");
    assert wake.parse("चुटकी चुटकी चुटकी","Chutki",false).isEmpty();
    assert wake.parse("चुटकी बेटी, समय बताओ","Chutki",false).equals("समय बताओ");
    assert wake.parse("चुटकी सो जाओ","Chutki",true).equals("सो जाओ");
    assert wake.parse("Chutkiness","Chutki",false)==null;
    assert wake.parse("maps Delhi","Chutki",false)==null;
    assert wake.parse("maps Delhi","Chutki",true).equals("maps Delhi");
    assert wake.parse("Mira, help","Mira",false).equals("help");
    assert wake.parse("माइक बंद करो","Chutki",false).equals("माइक बंद करो");
  }
}
