import Toybox.Lang;
import Toybox.Test;

(:test)
function testSmoke(logger as Test.Logger) as Boolean {
    logger.debug("smoke test");
    return true;
}
