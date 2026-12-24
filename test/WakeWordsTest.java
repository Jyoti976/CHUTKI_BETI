import ai.chutki.chutki_beti.WakeWords;
public class WakeWordsTest {
  public static void main(String[] args) {
    var wake = WakeWords.INSTANCE;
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
