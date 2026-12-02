/** JDK smoke test: proves the JVM that Spark runs on is installed and working. */
public class HelloWorld {
    public static void main(String[] args) {
        System.out.println("Hello, World!");
        System.out.println("java.version = " + System.getProperty("java.version"));
        System.out.println("java.vendor  = " + System.getProperty("java.vendor"));
        System.out.println("os           = " + System.getProperty("os.name") + " " + System.getProperty("os.arch"));
    }
}
